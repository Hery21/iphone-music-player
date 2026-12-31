package deck.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.drag
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import deck.core.Action
import deck.core.Library
import deck.core.Row as PageRow
import deck.core.RowKind
import deck.core.Screen
import deck.core.SongFilters
import deck.core.lettersOf
import deck.core.numberOfName
import deck.core.rowsOf
import deck.core.songsOf
import deck.core.titleOf
import kotlinx.coroutines.launch

val Tabs = listOf(Triple("Songs", "songs", Screen.Songs()), Triple("Playlists", "lists", Screen.Playlists),
    Triple("Search", "search", Screen.Search), Triple("Settings", "gear", Screen.Settings))

val SearchFilters = listOf("Songs", "Albums", "Artists", "Playlists")

@Composable
fun DeckScreen(state: DeckState, controls: Controls) {
    val palette = Palette.of(Store.look, Store.isLight)
    val isTape = Store.look == Look.Tape
    CompositionLocalProvider(LocalPalette provides palette) {
        Box(Modifier.fillMaxSize().background(palette.background)) {
            if (isTape) Pages(state, controls) else WheelLook(state, controls)
            val playing = state.playing
            if (isTape && playing != null && state.showsPlayer) {
                val isFavourite = Store.changes.let { controls.song()?.let { Store.library.has(it, Library.Kept.Favourites) } == true }
                NowPlaying(playing, state.upNext, isFavourite, controls, controls::act, { state.showsLyrics = true }) { state.showsPlayer = false }
                if (state.showsLyrics) Lyrics(playing, state.lyrics, state.lyricsNote, controls) { state.showsLyrics = false }
            }
            if (isTape) state.sheets.lastOrNull()?.let { Sheet(it, state, controls) }
            state.question?.let { Question(it) { state.question = null } }
            state.message?.let {
                Box(Modifier.safeDrawingPadding().padding(20.dp, 6.dp).fillMaxWidth().clip(RoundedCornerShape(8.dp)).background(palette.accent).padding(12.dp)) {
                    Words(it, 18, palette.accentInk, FontWeight.SemiBold, lines = 4)
                }
            }
        }
    }
    BackHandler(state.canGoBack) { state.back() }
    // The keyboard belongs to the page where the user typed.
    val focus = LocalFocusManager.current
    val keyboard = LocalSoftwareKeyboardController.current
    LaunchedEffect(state.showsPlayer, state.tab, state.depth, state.sheets) {
        if (state.question == null) {
            focus.clearFocus(true)
            keyboard?.hide()
        }
    }
}

/** The rows of the present page. */
@Composable
fun rowsNow(state: DeckState): List<PageRow> {
    val screen = state.screen
    if (screen is Screen.Queue) return state.upNext
    if (screen is Screen.Web || (screen is Screen.Search && state.query.isNotEmpty())) return state.web
    // Drawn again when something it shows has changed.
    return remember(screen, Store.changes, Store.phoneSongs, Store.isPlaying, Saver.saving, Sleep.text) { rowsOf(screen, Store.shelf()) }
}

/** Letters at the side of a long list. A finger on them goes to the names that begin so. */
@Composable
private fun Letters(letters: List<Pair<String, Int>>, list: LazyListState) {
    val scope = rememberCoroutineScope()
    Column(Modifier.fillMaxHeight().width(26.dp).pointerInput(letters) {
        var last = -1
        fun go(y: Float) {
            val row = letters[(y / size.height * letters.size).toInt().coerceIn(letters.indices)].second
            if (row != last) scope.launch { list.scrollToItem(row) }
            last = row
        }
        awaitEachGesture {
            val down = awaitFirstDown()
            down.consume()
            go(down.position.y)
            drag(down.id) {
                it.consume()
                go(it.position.y)
            }
        }
    }, Arrangement.SpaceEvenly, Alignment.CenterHorizontally) {
        for ((letter, _) in letters) Words(letter, 12, LocalPalette.current.dim, FontWeight.SemiBold)
    }
}

/** Whether the page is the row of covers, and has any. */
fun showsCovers(state: DeckState, rows: List<PageRow>) = (state.screen as? Screen.Songs)?.filter == 3 && rows.firstOrNull()?.kind == RowKind.List

@Composable
private fun Pages(state: DeckState, controls: Controls) {
    val palette = LocalPalette.current
    val screen = state.screen
    val rows = rowsNow(state)
    Column(Modifier.fillMaxSize().safeDrawingPadding().imePadding()) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 4.dp).height(52.dp), verticalAlignment = Alignment.CenterVertically) {
            if (state.depth > 1) Box(Modifier.size(44.dp).clickable { state.back() }, Alignment.Center) { Icon("back", description = "Back") }
            Words(titleOf(screen, Store.shelf()), if (state.depth > 1) 24 else 32, weight = FontWeight.Bold, modifier = Modifier.weight(1f).padding(horizontal = 12.dp))
            val songs = if (screen is Screen.Web) rows.mapNotNull { it.song } else songsOf(screen, Store.shelf())
            if (songs.isNotEmpty()) {
                if (state.depth > 1) Box(Modifier.size(44.dp).clickable { controls.act(Action.Play(songs, 0)) }, Alignment.Center) { Icon("play", description = "Play all") }
                Box(Modifier.size(48.dp).clickable { controls.act(Action.Play(songs, songs.indices.random(), true)) }, Alignment.Center) { Icon("shuffle", description = "Shuffle all") }
            }
        }
        if (screen is Screen.Search) SearchField(state, controls)
        if (screen is Screen.Songs) Filters(SongFilters, screen.filter) { state.replace(Screen.Songs(it)) }
        if (screen is Screen.Search) Filters(SearchFilters, state.searchFilter) { controls.filterSearch(it) }
        state.note?.takeIf { screen is Screen.Web || screen is Screen.Search }?.let { Words(it, 17, palette.dim, lines = 6, modifier = Modifier.padding(16.dp, 8.dp)) }
        if (showsCovers(state, rows)) CoverFlow(rows, state.selected.coerceIn(rows.indices), palette.background, { state.selected = it },
            { index -> rows[index].action?.let(controls::act) }, Modifier.weight(1f))
        else Row(Modifier.weight(1f)) {
            val list = key(screen) { rememberLazyListState() }
            LazyColumn(Modifier.weight(1f).fillMaxHeight(), list) {
                itemsIndexed(rows) { _, row -> TapeRow(row, state.playing?.id, controls::act) }
            }
            val letters = remember(screen, rows) { lettersOf(screen, rows) }
            if (letters.isNotEmpty()) Letters(letters, list)
        }
        if (WindowInsets.ime.getBottom(androidx.compose.ui.platform.LocalDensity.current) > 0) return@Column
        state.playing?.let { MiniPlayer(it, state, controls) }
        Row(Modifier.fillMaxWidth().height(58.dp)) {
            Tabs.forEachIndexed { index, (name, icon, _) ->
                val color = if (state.tab == index) palette.accent else palette.dim
                Column(Modifier.weight(1f).clickable { state.selectTab(index) }.padding(top = 8.dp), Arrangement.spacedBy(2.dp), Alignment.CenterHorizontally) {
                    Icon(icon, color)
                    Words(name, 14, color, FontWeight.SemiBold)
                }
            }
        }
    }
}

@Composable
private fun Filters(names: List<String>, chosen: Int, choose: (Int) -> Unit) {
    val palette = LocalPalette.current
    // With large letters they may be wider than the phone.
    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(16.dp, 4.dp, 16.dp, 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        names.forEachIndexed { index, name ->
            val on = index == chosen
            Box(Modifier.height(38.dp).clip(RoundedCornerShape(4.dp)).background(if (on) palette.accent else palette.key).clickable { choose(index) }
                .padding(horizontal = 14.dp), Alignment.Center) { Words(name, 16, if (on) palette.accentInk else palette.ink, FontWeight.SemiBold) }
        }
    }
}

@Composable
fun SearchField(state: DeckState, controls: Controls) {
    val palette = LocalPalette.current
    val focus = LocalFocusManager.current
    val keyboard = LocalSoftwareKeyboardController.current
    Box(Modifier.padding(16.dp, 2.dp).fillMaxWidth().clip(RoundedCornerShape(8.dp)).background(if (palette.look == Look.Tape) palette.key else palette.line).padding(16.dp, if (palette.look == Look.Tape) 12.dp else 7.dp)) {
        if (state.query.isEmpty()) Words("Song, artist or YouTube link", 19, palette.dim)
        BasicTextField(state.query, controls::type, Modifier.fillMaxWidth(), textStyle = TextStyle(color = palette.ink, fontSize = 19.sp, fontFamily = palette.family),
            singleLine = true, cursorBrush = SolidColor(palette.accent), keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
            keyboardActions = KeyboardActions(onSearch = {
                focus.clearFocus()
                keyboard?.hide()
                controls.act(Action.Search(state.query))
            }))
    }
}

@Composable
private fun MiniPlayer(playing: Playing, state: DeckState, controls: Controls) {
    val number = numberOfName(playing.album ?: playing.title)
    val colors = tapeColors(number)
    Row(Modifier.padding(10.dp, 4.dp).fillMaxWidth().height(54.dp).clip(RoundedCornerShape(6.dp)).background(colors[0]).clickable { state.showsPlayer = true },
        verticalAlignment = Alignment.CenterVertically) {
        Cover(playing.imageUrl, number, 54.dp, 0.dp)
        Column(Modifier.weight(1f).padding(horizontal = 10.dp)) {
            Words(playing.title, 19, colors[2], FontWeight.Bold)
            Words(if (playing.isLoading) "Loading\u2026" else playing.problem ?: playing.artist ?: "Unknown artist", 14, colors[2])
        }
        Box(Modifier.size(46.dp).clickable(onClick = controls::toggle), Alignment.Center) {
            Icon(if (playing.isPlaying) "pause" else "play", colors[2], description = if (playing.isPlaying) "Pause" else "Play")
        }
        Box(Modifier.size(46.dp).clickable(onClick = controls::next), Alignment.Center) { Icon("next", colors[2], description = "Next") }
    }
}

/** What can be done with something, on a sheet over whatever is on the screen. */
@Composable
private fun Sheet(sheet: SheetPage, state: DeckState, controls: Controls) {
    val palette = LocalPalette.current
    Box(Modifier.fillMaxSize().background(Color(0x8C000000)).pointerInput(Unit) { detectTapGestures { state.sheets = emptyList() } }, Alignment.BottomCenter) {
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp, 12.dp)).background(palette.paper).pointerInput(Unit) { detectTapGestures {} }.navigationBarsPadding()) {
            Row(Modifier.fillMaxWidth().padding(start = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                Words(sheet.title, 21, weight = FontWeight.Bold, modifier = Modifier.weight(1f).padding(vertical = 14.dp))
                Box(Modifier.size(48.dp).clickable { state.sheets = emptyList() }, Alignment.Center) { Icon("down", description = "Close") }
            }
            LazyColumn(Modifier.heightIn(max = 460.dp)) { itemsIndexed(sheet.rows) { _, row -> TapeRow(row, null, controls::act) } }
        }
    }
    BackHandler { state.sheets = state.sheets.dropLast(1) }
}

/** A name to type, or a yes to give. */
class Ask(val title: String, val text: String?, val button: String, val done: (String) -> Unit)

@Composable
private fun Question(ask: Ask, close: () -> Unit) {
    val palette = LocalPalette.current
    var text by remember(ask) { mutableStateOf(ask.text ?: "") }
    // The keyboard comes up at once, with the cursor in the box.
    val focus = remember { FocusRequester() }
    LaunchedEffect(ask) { if (ask.text != null) focus.requestFocus() }
    Box(Modifier.fillMaxSize().background(Color(0x8C000000)).pointerInput(Unit) { detectTapGestures { close() } }.safeDrawingPadding().imePadding(), Alignment.Center) {
        Column(Modifier.padding(28.dp).fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(palette.paper).pointerInput(Unit) { detectTapGestures {} }.padding(20.dp)) {
            Words(ask.title, 21, weight = FontWeight.Bold, lines = 4)
            if (ask.text != null) Box(Modifier.padding(top = 14.dp).fillMaxWidth().clip(RoundedCornerShape(6.dp)).background(palette.key).padding(14.dp)) {
                BasicTextField(text, { text = it }, Modifier.fillMaxWidth().focusRequester(focus), textStyle = TextStyle(color = palette.ink, fontSize = 19.sp, fontFamily = palette.family),
                    singleLine = true, cursorBrush = SolidColor(palette.accent))
            }
            Row(Modifier.fillMaxWidth().padding(top = 16.dp), Arrangement.End) {
                Words("Cancel", 19, palette.dim, FontWeight.SemiBold, Modifier.clickable { close() }.padding(16.dp, 8.dp))
                Words(ask.button, 19, palette.accent, FontWeight.Bold, Modifier.clickable {
                    close()
                    ask.done(text)
                }.padding(16.dp, 8.dp))
            }
        }
    }
    BackHandler { close() }
}

class SheetPage(val title: String, val rows: List<PageRow>)
