package deck.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import deck.core.Song
import deck.core.numberOfName
import deck.core.timeText

// The colours of Tape, dark. The looks themselves come with milestone A2.
private val Background = Color(0xFF1E1B2E)
private val Surface = Color(0xFF2B2540)
private val Ink = Color(0xFFFFFFFF)
private val Dim = Color(0xFFA9A3C2)
private val Accent = Color(0xFFFFA24D)
private val Covers = listOf(0xFF4DB38A, 0xFFE986B8, 0xFFF2694B, 0xFF5B8DEF, 0xFFF4C04E, 0xFF8E6FD8).map(::Color)

@Composable
private fun Words(text: String, size: Int, color: Color = Ink, weight: FontWeight = FontWeight.Medium, modifier: Modifier = Modifier, lines: Int = 1) =
    BasicText(text, modifier, TextStyle(color = color, fontSize = size.sp, fontWeight = weight), maxLines = lines, overflow = TextOverflow.Ellipsis)

@Composable
fun DeckScreen(state: DeckState, play: (List<Song>, Int) -> Unit, search: (String) -> Unit, askForSongs: () -> Unit, toggle: () -> Unit, next: () -> Unit) {
    var tab by rememberSaveable { mutableIntStateOf(0) }
    BackHandler(tab != 0) { tab = 0 }
    Column(Modifier.fillMaxSize().background(Background).safeDrawingPadding().imePadding()) {
        Box(Modifier.weight(1f)) {
            if (tab == 0) Songs(state, play, askForSongs) else Search(state, play, search)
        }
        state.playing?.let { MiniPlayer(it, toggle, next) }
        Row(Modifier.fillMaxWidth().height(56.dp)) {
            listOf("Songs", "Search").forEachIndexed { index, name ->
                Box(Modifier.weight(1f).height(56.dp).clickable { tab = index }, Alignment.Center) {
                    Words(name, 15, if (tab == index) Accent else Dim, FontWeight.SemiBold)
                }
            }
        }
    }
}

@Composable
private fun Songs(state: DeckState, play: (List<Song>, Int) -> Unit, askForSongs: () -> Unit) = Column {
    Words("Songs", 32, weight = FontWeight.Bold, modifier = Modifier.padding(16.dp, 8.dp))
    when {
        !state.mayReadSongs -> Box(Modifier.clickable(onClick = askForSongs).padding(16.dp)) {
            Words("Deck may not see your music yet. Tap here to allow it. If nothing happens, allow it in Settings, Apps, Deck.", 16, Dim, lines = 5)
        }
        state.songs.isEmpty() -> Words("No songs on this phone yet. Copy some into its Music folder, or use Search.", 16, Dim, modifier = Modifier.padding(16.dp), lines = 5)
        else -> SongList(state.songs, state.playing?.id, play)
    }
}

@Composable
private fun Search(state: DeckState, play: (List<Song>, Int) -> Unit, search: (String) -> Unit) = Column {
    var query by rememberSaveable { mutableStateOf("") }
    val focus = LocalFocusManager.current
    Box(Modifier.padding(16.dp, 8.dp).fillMaxWidth().clip(RoundedCornerShape(8.dp)).background(Surface).padding(16.dp, 14.dp)) {
        if (query.isEmpty()) Words("Song, artist or YouTube link", 17, Dim)
        BasicTextField(query, { query = it }, Modifier.fillMaxWidth(), textStyle = TextStyle(color = Ink, fontSize = 17.sp), singleLine = true,
            cursorBrush = SolidColor(Accent), keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
            keyboardActions = KeyboardActions(onSearch = {
                focus.clearFocus()
                search(query)
            }))
    }
    state.searchNote?.let { Words(it, 16, Dim, modifier = Modifier.padding(16.dp), lines = 6) }
    SongList(state.found, state.playing?.id, play)
}

@Composable
private fun SongList(songs: List<Song>, playing: String?, play: (List<Song>, Int) -> Unit) = LazyColumn(Modifier.fillMaxSize()) {
    itemsIndexed(songs, { _, song -> song.id }) { index, song ->
        Row(Modifier.fillMaxWidth().clickable { play(songs, index) }.padding(16.dp, 7.dp), verticalAlignment = Alignment.CenterVertically) {
            Cover(song.imageUrl, song.album ?: song.title, 46)
            Column(Modifier.weight(1f).padding(12.dp, 0.dp)) {
                Words(song.title, 17, if (song.id == playing) Accent else Ink, FontWeight.SemiBold)
                Words(song.artist ?: "Unknown artist", 14, Dim)
            }
            if (song.duration > 0) Words(timeText(song.duration), 14, Dim)
        }
    }
}

@Composable
private fun Cover(url: String?, name: String, size: Int) = Box(
    Modifier.size(size.dp).clip(RoundedCornerShape(4.dp)).background(Covers[(numberOfName(name) % 6u).toInt()]),
) {
    AsyncImage(url, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
}

@Composable
private fun MiniPlayer(playing: Playing, toggle: () -> Unit, next: () -> Unit) = Row(
    Modifier.padding(10.dp, 4.dp).fillMaxWidth().clip(RoundedCornerShape(8.dp)).background(Surface).padding(8.dp),
    verticalAlignment = Alignment.CenterVertically,
) {
    Cover(playing.imageUrl, playing.title, 46)
    Column(Modifier.weight(1f).padding(12.dp, 0.dp)) {
        Words(playing.title, 16, weight = FontWeight.SemiBold)
        Words(playing.problem ?: if (playing.isLoading) "Loading\u2026" else playing.artist ?: "Unknown artist", 13, Dim, lines = if (playing.problem != null) 3 else 1)
    }
    Key(if (playing.isPlaying || playing.isLoading) "Pause" else "Play", Accent, toggle)
    Key("Next", Ink, next)
}

@Composable
private fun Key(name: String, color: Color, action: () -> Unit) =
    Box(Modifier.size(58.dp, 48.dp).clickable(onClickLabel = name, onClick = action), Alignment.Center) { Words(name, 14, color, FontWeight.Bold) }
