package deck.app

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import deck.core.Action
import deck.core.Library
import deck.core.Row as PageRow
import deck.core.RowKind
import deck.core.Screen
import deck.core.SongFilters
import deck.core.lyricLineAt
import deck.core.numberOfName
import deck.core.titleOf
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * The two looks with a click wheel. Wheel has tabs and a bright screen; Classic is like the small players of old, with a menu
 * in place of tabs. Options, which Tape shows on a sheet, are pages here, so that the wheel can go through them.
 */
@Composable
fun WheelLook(state: DeckState, controls: Controls) = BoxWithConstraints(Modifier.fillMaxSize().safeDrawingPadding(), Alignment.TopCenter) {
    val palette = LocalPalette.current
    val isClassic = palette.look == Look.Classic
    val sheet = state.sheets.lastOrNull()
    val rows = sheet?.rows ?: rowsNow(state)
    val covers = sheet == null && showsCovers(state, rows)
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    // Each page has a list of its own, which goes to the chosen row when the page is shown again.
    val list = key(state.screen, state.depth, sheet) { rememberLazyListState() }
    val words = rememberLazyListState()
    // Compose takes two references to a function inside this one for the same, whatever they caught. So the functions below must
    // not catch the rows and the list of the page that was there when they were made, but ask for the present ones.
    val shownRows by rememberUpdatedState(rows)
    val shownList by rememberUpdatedState(list)
    val shownCovers by rememberUpdatedState(covers)

    fun turn(steps: Int) {
        focus.clearFocus()
        when {
            state.showsLyrics -> scope.launch { words.scrollBy(steps * 90f) }
            state.showsPlayer -> controls.volume(steps)
            else -> {
                var from = state.selected
                // After scrolling with a finger, the wheel goes on where the user is looking.
                val seen = shownList.layoutInfo.visibleItemsInfo
                if (!shownCovers && seen.isNotEmpty() && (from < seen.first().index - 1 || from > seen.last().index + 1)) {
                    from = if (steps > 0) seen.first().index - 1 else seen.last().index + 1
                }
                state.selected = (from + steps).coerceIn(0, maxOf(0, shownRows.lastIndex))
            }
        }
    }

    fun press(key: WheelKey) {
        focus.clearFocus()
        when (key) {
            WheelKey.Menu -> if (state.canGoBack && (state.showsPlayer || state.depth > 1 || state.sheets.isNotEmpty())) state.back()
                else if (Store.look == Look.Wheel) state.selectTab((state.tab + 1) % 4)
            WheelKey.Previous -> controls.previous()
            WheelKey.Next -> controls.next()
            WheelKey.Play -> controls.toggle()
            WheelKey.Centre -> if (state.showsPlayer) state.showsLyrics = !state.showsLyrics
                else shownRows.getOrNull(state.selected)?.let { actionOf(it) }?.let(controls::act)
        }
    }

    fun hold(key: WheelKey): Boolean {
        if (state.showsPlayer) return false
        if (key == WheelKey.Centre) {
            controls.act(shownRows.getOrNull(state.selected)?.hold ?: return false)
            return true
        }
        if (key != WheelKey.Play || state.playing == null) return false
        state.showsPlayer = true
        return true
    }

    @Composable
    fun Display(modifier: Modifier) = Column(modifier.background(palette.paper)) {
        val playing = state.playing
        if (isClassic) ClassicBar(sheet?.title ?: if (state.showsLyrics) "Lyrics" else if (state.showsPlayer) "Now Playing" else titleNow(state), playing)
        Box(Modifier.weight(1f).fillMaxWidth()) {
            when {
                playing != null && state.showsLyrics && sheet == null -> WheelLyrics(playing, state, controls, words)
                playing != null && state.showsPlayer && sheet == null -> WheelPlaying(playing, state, controls)
                else -> WheelPage(state, controls, rows, covers, list)
            }
        }
    }

    val wide = maxWidth
    val high = maxHeight
    if (isClassic) {
        // On tall phones the player stays as it was, with space around it.
        val body = wide - 12.dp
        val wheel = body * 0.665f
        val height = min(high - 8.dp, body * 1.78f)
        Column(Modifier.align(Alignment.Center).size(body, height).clip(RoundedCornerShape(26.dp)).background(palette.hub).padding(14.dp),
            Arrangement.SpaceBetween, Alignment.CenterHorizontally) {
            Display(Modifier.fillMaxWidth().height(height - wheel - 66.dp).clip(RoundedCornerShape(7.dp)).border(3.dp, palette.edge, RoundedCornerShape(7.dp)).padding(3.dp))
            Wheel(wheel, playing(state), ::turn, ::press, ::hold, Modifier.padding(bottom = 10.dp))
        }
    } else {
        val wheel = min(206.dp + maxOf(0f, high.value - 548).dp / 3, wide - 60.dp)
        Column(Modifier.fillMaxSize().padding(10.dp, 2.dp, 10.dp, 9.dp), Arrangement.SpaceBetween, Alignment.CenterHorizontally) {
            Display(Modifier.fillMaxWidth().height(high - wheel - 20.dp).clip(RoundedCornerShape(8.dp)).border(2.dp, palette.edge, RoundedCornerShape(8.dp)).padding(2.dp))
            Wheel(wheel, playing(state), ::turn, ::press, ::hold)
        }
    }
}

private fun playing(state: DeckState) = state.playing?.isPlaying == true

/** Albums and artists are the songs' page with a filter, and have no key of their own that says so in Classic. */
@Composable
private fun titleNow(state: DeckState): String {
    val screen = state.screen
    return if (screen is Screen.Songs) SongFilters[screen.filter] else titleOf(screen, Store.shelf())
}

/** A row with choices goes on to the next one. */
private fun actionOf(row: PageRow): Action? = if (row.kind == RowKind.Choice) row.choices[(row.choice + 1) % row.choices.size].second else row.action

@Composable
private fun WheelPage(state: DeckState, controls: Controls, rows: List<PageRow>, covers: Boolean, list: LazyListState) = Column {
    val palette = LocalPalette.current
    val isClassic = palette.look == Look.Classic
    val sheet = state.sheets.lastOrNull()
    val screen = state.screen
    val isMenu = screen is Screen.Menu && sheet == null
    if (!isClassic) {
        if (state.depth == 1 && sheet == null) Tabs(state) else Row(Modifier.fillMaxWidth().height(44.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(40.dp, 44.dp).clickable { state.back() }, Alignment.Center) { Icon("back", description = "Back") }
            Words(sheet?.title ?: titleNow(state), 18, weight = FontWeight.Bold, modifier = Modifier.weight(1f))
        }
        Line()
    }
    if (sheet == null && screen is Screen.Search) SearchField(state, controls)
    if (sheet == null && screen is Screen.Search) Chips(SearchFilters, state.searchFilter) { controls.filterSearch(it) }
    if (sheet == null && screen is Screen.Songs && !isClassic) Chips(SongFilters, screen.filter) { state.replace(Screen.Songs(it)) }
    state.note?.takeIf { sheet == null && (screen is Screen.Web || screen is Screen.Search) }?.let {
        Words(it, 15, palette.dim, lines = 5, modifier = Modifier.padding(12.dp, 6.dp))
    }
    Row(Modifier.weight(1f)) {
        if (covers) {
            CoverFlow(rows, state.selected.coerceIn(rows.indices), palette.paper, { state.selected = it }, { index -> rows[index].action?.let(controls::act) }, Modifier.weight(1f))
        } else {
            LaunchedEffect(state.selected, rows.size) { list.show(state.selected) }
            LazyColumn(Modifier.weight(if (isMenu) 0.54f else 1f).fillMaxHeight(), list) {
                itemsIndexed(rows) { index, row ->
                    WheelRow(row, index == state.selected, row.song != null && row.song?.id == state.playing?.id, if (isMenu) 30 else if (row.song != null || row.kind == RowKind.List) 50 else 40,
                        !isClassic, { state.selected = index; actionOf(row)?.let(controls::act) }, row.hold?.let { { controls.act(it) } }, controls::act)
                }
            }
            if (isMenu) Preview(state, Modifier.weight(0.46f))
        }
    }
    val playing = state.playing
    if (playing != null && !isClassic) {
        Row(Modifier.fillMaxWidth().height(32.dp).background(palette.line).clickable { state.showsPlayer = true }.padding(horizontal = 12.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Icon(if (playing.isPlaying) "play" else "pause", size = 12.dp)
            Words(listOfNotNull(playing.title, playing.artist).joinToString(", "), 14, weight = FontWeight.SemiBold)
        }
    }
}

/** Scrolls only as far as is needed to see a row whole. */
private suspend fun LazyListState.show(index: Int) {
    val seen = layoutInfo.visibleItemsInfo
    val item = seen.firstOrNull { it.index == index }
    when {
        item == null -> scrollToItem(if (seen.isEmpty() || index < seen.first().index) index else maxOf(0, index - seen.size + 2))
        item.offset < 0 -> scrollToItem(index)
        item.offset + item.size > layoutInfo.viewportEndOffset -> scrollBy((item.offset + item.size - layoutInfo.viewportEndOffset).toFloat())
    }
}

@Composable
private fun Line() = Box(Modifier.fillMaxWidth().height(1.dp).background(LocalPalette.current.line))

@Composable
private fun Tabs(state: DeckState) = Row(Modifier.fillMaxWidth().height(52.dp)) {
    val palette = LocalPalette.current
    Tabs.forEachIndexed { index, (name, icon, _) ->
        val color = if (index == state.tab) palette.ink else palette.dim
        Column(Modifier.weight(1f).fillMaxHeight().clickable { state.selectTab(index) }, Arrangement.Center, Alignment.CenterHorizontally) {
            Icon(icon, color, 20.dp)
            Words(name, 13, color, FontWeight.SemiBold)
        }
    }
}

@Composable
private fun Chips(names: List<String>, chosen: Int, choose: (Int) -> Unit) =
    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(8.dp, 5.dp), Arrangement.spacedBy(5.dp)) {
    val palette = LocalPalette.current
    names.forEachIndexed { index, name ->
        val on = index == chosen
        Box(Modifier.height(32.dp).clip(RoundedCornerShape(16.dp)).background(if (on) palette.accent else palette.chip).clickable { choose(index) }.padding(horizontal = 11.dp),
            Alignment.Center) { Words(name, 13, if (on) palette.accentInk else palette.ink, FontWeight.SemiBold) }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun WheelRow(row: PageRow, isChosen: Boolean, isPlaying: Boolean, height: Int, showsIcon: Boolean, press: () -> Unit, hold: (() -> Unit)?, act: (Action) -> Unit) {
    val palette = LocalPalette.current
    if (row.kind == RowKind.Equalizer) return Faders(Modifier.padding(horizontal = 10.dp, vertical = 4.dp).height(170.dp), act)
    if (row.kind == RowKind.Note) {
        // A note cannot be chosen, but the wheel must show where it is.
        return Words(row.title, 15, if (isChosen) palette.ink else palette.dim, lines = 12, modifier = Modifier.fillMaxWidth().padding(12.dp, 9.dp))
    }
    val ink = if (isChosen) palette.accentInk else palette.ink
    val dim = if (isChosen) palette.accentInk else palette.dim
    Row(Modifier.fillMaxWidth().height(height.dp).then(if (isChosen) Modifier.background(palette.selection) else Modifier).combinedClickable(onClick = press, onLongClick = hold)
        .padding(horizontal = 12.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        val hasCover = row.kind == RowKind.Song || row.kind == RowKind.List
        if (hasCover) Cover(row.imageUrl ?: row.song?.let(Store::coverOf), row.colors, 40.dp, 0.dp)
        else if (showsIcon && row.icon != null) Icon(row.icon!!, if (isChosen) palette.accentInk else palette.accent, 20.dp)
        Column(Modifier.weight(1f)) {
            Words(row.title, 16, ink, FontWeight.SemiBold)
            val detail = if (row.kind == RowKind.Song) row.detail ?: "Unknown artist" else row.detail
            if (detail != null) Words(detail, 13, dim)
        }
        if (isPlaying) Icon("play", ink, 12.dp)
        val value = if (row.kind == RowKind.Choice) row.choices[row.choice].first else if (row.kind == RowKind.List) null else row.value
        val button = row.button
        if (button != null) RowButton(button, act, ink)
        else if (value != null) Words(value, if (row.kind == RowKind.Song) 13 else 15, if (row.kind == RowKind.Song) dim else ink, FontWeight.SemiBold)
        if (row.opens && isChosen && !showsIcon) Icon("forward", ink, 16.dp)
    }
}

/** What Classic has at the top: a title, whether music plays, and what Android's own bar would say, which is hidden in this look. */
@Composable
private fun ClassicBar(title: String, playing: Playing?) {
    val palette = LocalPalette.current
    val isLight = palette == Palette.of(Look.Classic, true)
    val shine = if (isLight) listOf(Color(0xFFFAFAFB), Color(0xFFD3D5D9)) else listOf(Color(0xFF2B2B2E), Color(0xFF48484D))
    val context = LocalContext.current
    var status by remember { mutableStateOf(PhoneStatus.read(context)) }
    LaunchedEffect(Unit) {
        while (true) {
            status = PhoneStatus.read(context)
            delay(2000)
        }
    }
    Row(Modifier.fillMaxWidth().height(26.dp).background(Brush.verticalGradient(shine)).padding(horizontal = 9.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        Words(title, 14, weight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
        if (playing != null) Icon(if (playing.isPlaying) "play" else "pause", palette.accent, 12.dp)
        Signal(status.signal)
        Words(status.time, 13, weight = FontWeight.SemiBold)
        Battery(status)
    }
}

/** Four bars. Without a connection all are faint, with a line through them. */
@Composable
private fun Signal(level: Int?) {
    val ink = LocalPalette.current.ink
    Canvas(Modifier.size(15.dp, 11.dp).semantics { contentDescription = if (level == null) "No connection" else "Signal $level of 4" }) {
        val wide = size.width / 5.5f
        for (bar in 0 until 4) {
            val high = size.height * (bar + 1) / 4
            drawRect(ink.copy(alpha = if (level != null && bar < level) 1f else 0.3f), Offset(bar * wide * 1.5f, size.height - high), Size(wide, high))
        }
        if (level == null) drawLine(ink, Offset(0f, 0f), Offset(size.width, size.height), 1.5.dp.toPx())
    }
}

@Composable
private fun Battery(status: PhoneStatus) {
    val ink = LocalPalette.current.ink
    Canvas(Modifier.size(26.dp, 11.dp).semantics { contentDescription = "Battery ${(status.battery * 100).toInt()}%" }) {
        val line = 1.dp.toPx()
        val width = size.width - 3 * line
        val color = if (status.battery <= 0.2f && !status.isCharging) Color(0xFFE5484D) else Color(0xFF4CC25A)
        drawRect(ink, Offset(line / 2, line / 2), Size(width - line, size.height - line), style = Stroke(line))
        drawRect(ink, Offset(width, size.height / 4), Size(2 * line, size.height / 2))
        drawRect(color, Offset(1.5f * line, 1.5f * line), Size((width - 3 * line) * status.battery, size.height - 3 * line))
        // A bolt while it charges.
        if (status.isCharging) drawPath(Path().apply {
            moveTo(width * 0.56f, line)
            lineTo(width * 0.36f, size.height * 0.56f)
            lineTo(width * 0.5f, size.height * 0.56f)
            lineTo(width * 0.44f, size.height - line)
            lineTo(width * 0.64f, size.height * 0.44f)
            lineTo(width * 0.5f, size.height * 0.44f)
            close()
        }, ink)
    }
}

/** A cover beside the menu, larger than its place and slowly moving: the song that plays, or any from this phone. */
@Composable
private fun Preview(state: DeckState, modifier: Modifier) = BoxWithConstraints(modifier.fillMaxHeight().clipToBounds(), Alignment.Center) {
    val any = remember(Store.phoneSongs) { Store.phoneSongs.randomOrNull() }
    val playing = state.playing
    val url = if (playing != null) playing.imageUrl else any?.let(Store::coverOf)
    val name = playing?.let { it.album ?: it.title } ?: any?.let { it.album ?: it.title } ?: "Deck"
    val size = maxHeight * 1.1f
    val reach = (size - maxWidth) / 2 - 2.dp
    val way by rememberInfiniteTransition(label = "preview").animateFloat(1f, -1f, infiniteRepeatable(tween(14_000, easing = LinearEasing), RepeatMode.Reverse), label = "way")
    Box(Modifier.offset { androidx.compose.ui.unit.IntOffset((reach * way).roundToPx(), 0) }.requiredSize(size)) { Cover(url, numberOfName(name), size, 0.dp) }
    Box(Modifier.align(Alignment.CenterStart).fillMaxHeight().width(maxWidth / 2).background(Brush.horizontalGradient(listOf(Color(0x73000000), Color.Transparent))))
}

@Composable
private fun WheelPlaying(playing: Playing, state: DeckState, controls: Controls) = Column(Modifier.fillMaxSize().padding(top = 8.dp)) {
    val palette = LocalPalette.current
    BoxWithConstraints(Modifier.weight(1f).fillMaxWidth().padding(horizontal = 14.dp)) {
        val cover = min(maxWidth * 0.5f, maxHeight)
        Row(Modifier.fillMaxSize(), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            Cover(playing.imageUrl, colorsOf(playing.album, playing.title), cover, 0.dp)
            Column(Modifier.weight(1f), Arrangement.spacedBy(6.dp)) {
                Words(playing.title, 20, weight = FontWeight.Bold, lines = 3)
                Words(playing.problem ?: if (playing.isLoading) "Loading\u2026" else playing.artist ?: "Unknown artist", 15, palette.dim, lines = if (playing.problem != null) 6 else 2)
                if (playing.problem == null) playing.album?.let { Words(it, 13, palette.dim, lines = 2) }
            }
        }
    }
    SeekBar(playing, controls::seek)
    val isFavourite = Store.changes.let { controls.song()?.let { Store.library.has(it, Library.Kept.Favourites) } == true }
    Row(Modifier.fillMaxWidth().height(46.dp)) {
        @Composable
        fun key(icon: String, name: String, on: Boolean, act: () -> Unit) =
            Box(Modifier.weight(1f).fillMaxHeight().clickable(onClick = act), Alignment.Center) { Icon(icon, if (on) palette.accent else palette.ink, description = name) }
        key("shuffle", "Shuffle", playing.isShuffled, controls::shuffle)
        key(if (isFavourite) "heartFull" else "heart", "Favourite", isFavourite) { controls.song()?.let { controls.act(Action.Favourite(it, !isFavourite)) } }
        key("lyrics", "Lyrics", false) { state.showsLyrics = true }
        key("queue", "Up next", false) { controls.act(Action.Open(Screen.Queue)) }
        key(if (playing.repeat == 1) "repeatOne" else "repeat", "Repeat", playing.repeat != 0, controls::repeat)
    }
}

@Composable
private fun WheelLyrics(playing: Playing, state: DeckState, controls: Controls, list: LazyListState) = Column(Modifier.fillMaxSize()) {
    val palette = LocalPalette.current
    val present = lyricLineAt(state.lyrics, playing.position / 1000.0 + 0.2)
    LaunchedEffect(present, state.lyrics) { if (present != null && !list.isScrollInProgress) list.animateScrollToItem(maxOf(0, present - 3)) }
    Row(Modifier.fillMaxWidth().height(40.dp).padding(start = 14.dp), verticalAlignment = Alignment.CenterVertically) {
        Words(playing.title, 14, palette.dim, FontWeight.SemiBold, Modifier.weight(1f))
        Box(Modifier.size(44.dp, 40.dp).clickable { state.showsLyrics = false }, Alignment.Center) { Icon("down", description = "Close lyrics") }
    }
    LazyColumn(Modifier.weight(1f).fillMaxWidth(), list) {
        state.lyricsNote?.let { note -> item { Words(note, 16, palette.dim, lines = 5, modifier = Modifier.padding(14.dp, 8.dp)) } }
        itemsIndexed(state.lyrics) { index, line ->
            Words(line.text.ifEmpty { "\u266a" }, 18, if (index == present) palette.accent else palette.dim, FontWeight.SemiBold, lines = 4,
                modifier = Modifier.fillMaxWidth().clickable { line.time?.let { controls.seek((it * 1000).toLong()) } }.padding(14.dp, 5.dp))
        }
    }
}
