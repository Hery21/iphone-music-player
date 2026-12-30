package deck.app

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.withInfiniteAnimationFrameMillis
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import coil3.compose.AsyncImagePainter
import coil3.compose.rememberAsyncImagePainter
import deck.core.Action
import deck.core.LyricLine
import deck.core.Row as PageRow
import deck.core.lyricLineAt
import deck.core.reelRadius
import deck.core.timeText
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.roundToInt

/** A cassette whose reels turn and fill as the song plays. */
@Composable
fun Cassette(colors: UInt, title: String, progress: Float, isTurning: Boolean, modifier: Modifier = Modifier) {
    var angle by remember { mutableFloatStateOf(0f) }
    LaunchedEffect(isTurning) {
        var last = 0L
        while (isTurning) withInfiniteAnimationFrameMillis { now ->
            if (last != 0L) angle += (now - last) * 0.0025f
            last = now
        }
    }
    val stripes = tapeColors(colors)
    BoxWithConstraints(modifier) {
        val width = maxWidth
        Canvas(Modifier.fillMaxSize()) {
            val w = size.width
            val h = size.height
            drawRoundRect(Color(0xFFE8E4DC), cornerRadius = CornerRadius(w * 0.04f))
            drawRoundRect(Color(0xFFFFFDF5), Offset(w * 0.05f, h * 0.06f), Size(w * 0.9f, h * 0.68f), CornerRadius(w * 0.02f))
            stripes.forEachIndexed { i, color -> drawRect(color, Offset(w * 0.05f, h * (0.3f + 0.13f * i)), Size(w * 0.9f, h * 0.13f)) }
            drawRoundRect(Color(0xFF241A14), Offset(w * 0.2f, h * 0.36f), Size(w * 0.6f, h * 0.27f), CornerRadius(h * 0.135f))
            drawRect(Color(0xFFD5CCE0), Offset(w * 0.38f, h * 0.39f), Size(w * 0.24f, h * 0.21f))
            for ((x, amount) in listOf(0.31f to 1 - progress, 0.69f to progress)) {
                val centre = Offset(w * x, h * 0.495f)
                drawCircle(Color(0xFF3A2A1E), reelRadius(amount.toDouble(), (h * 0.09f).toDouble(), (h * 0.15f).toDouble()).toFloat(), centre)
                drawCircle(Color.White, h * 0.08f, centre)
                drawCircle(Color(0xFF3B3356), h * 0.04f, centre)
                for (tooth in 0 until 6) {
                    val a = angle + tooth * (PI / 3).toFloat()
                    drawCircle(Color(0xFF3B3356), h * 0.014f, centre + Offset(cos(a) * h * 0.062f, sin(a) * h * 0.062f))
                }
            }
            drawRoundRect(Color(0xFFCFC8BA), Offset(w * 0.22f, h * 0.8f), Size(w * 0.56f, h * 0.2f), CornerRadius(w * 0.01f))
            for (x in listOf(0.31f, 0.69f)) drawCircle(Color(0xFF6B6480), h * 0.025f, Offset(w * x, h * 0.9f))
        }
        Words(title, (width.value * 0.055f).roundToInt(), Color(0xFF2b2540), family = Hand, modifier = Modifier.offset(width * 0.09f, width * 0.05f).fillMaxWidth(0.8f))
    }
}

@Composable
private fun IconKey(icon: String, description: String, color: Color = LocalPalette.current.ink, action: () -> Unit) =
    Box(Modifier.size(44.dp).clickable(onClick = action), Alignment.Center) { Icon(icon, color, 22.dp, description) }

/** The keys of the deck. */
@Composable
fun Keys(playing: Playing, controls: Controls) {
    val palette = LocalPalette.current
    Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        @Composable
        fun key(icon: String, description: String, down: Boolean = false, action: () -> Unit) {
            Box(Modifier.weight(1f).height(48.dp).clip(RoundedCornerShape(5.dp)).background(palette.edge).clickable(onClick = action)) {
                Box(Modifier.padding(top = if (down) 2.dp else 0.dp).fillMaxWidth().height(44.dp).clip(RoundedCornerShape(5.dp))
                    .background(if (down) palette.accent else palette.key), Alignment.Center) { Icon(icon, if (down) palette.accentInk else palette.ink, 22.dp, description) }
            }
        }
        key("previous", "Previous", action = controls::previous)
        key(if (playing.isPlaying) "pause" else "play", if (playing.isPlaying) "Pause" else "Play", playing.isPlaying, controls::toggle)
        key("next", "Next", action = controls::next)
        key("shuffle", "Shuffle", playing.isShuffled, controls::shuffle)
        key(if (playing.repeat == 1) "repeatOne" else "repeat", "Repeat", playing.repeat != 0, controls::repeat)
    }
}

/** Shows where the song is, and lets the user move it. */
@Composable
private fun SeekBar(playing: Playing, seek: (Long) -> Unit) {
    val palette = LocalPalette.current
    var dragged by remember(playing.id) { mutableStateOf<Float?>(null) }
    val part = dragged ?: if (playing.duration > 0) (playing.position.toFloat() / playing.duration).coerceIn(0f, 1f) else 0f
    Column(Modifier.padding(horizontal = 16.dp)) {
        Canvas(Modifier.fillMaxWidth().height(28.dp).semantics { contentDescription = "Position" }
            .pointerInput(playing.id, playing.duration) {
                detectTapGestures { seek((it.x / size.width * playing.duration).toLong()) }
            }
            .pointerInput(playing.id, playing.duration) {
                detectHorizontalDragGestures(
                    onDragEnd = {
                        dragged?.let { seek((it * playing.duration).toLong()) }
                        dragged = null
                    },
                    onDragCancel = { dragged = null },
                ) { change, _ -> dragged = (change.position.x / size.width).coerceIn(0f, 1f) }
            }) {
            val y = size.height / 2
            val high = 7.dp.toPx()
            drawRoundRect(palette.line, Offset(0f, y - high / 2), Size(size.width, high), CornerRadius(high))
            drawRoundRect(palette.accent, Offset(0f, y - high / 2), Size(size.width * part, high), CornerRadius(high))
            drawCircle(palette.accent, 8.dp.toPx(), Offset(size.width * part, y))
        }
        Row(Modifier.fillMaxWidth()) {
            Words(timeText((part * playing.duration) / 1000.0), 14, palette.dim)
            Words(playing.quality ?: "", 14, palette.dim, modifier = Modifier.weight(1f), align = TextAlign.Center)
            Words(if (playing.duration > 0) timeText(playing.duration / 1000.0) else "", 14, palette.dim)
        }
    }
}

/** From top to bottom: the cover or cassette, the song, the seek bar with the keys, and what comes next. */
@Composable
fun NowPlaying(playing: Playing, upNext: List<PageRow>, isFavourite: Boolean, controls: Controls, act: (Action) -> Unit, openLyrics: () -> Unit, close: () -> Unit) {
    val palette = LocalPalette.current
    val list = rememberLazyListState()
    // The cover becomes small as soon as the user looks through what comes next.
    var expanded by remember { mutableStateOf(false) }
    LaunchedEffect(list.isScrollInProgress) {
        if (list.isScrollInProgress && list.firstVisibleItemScrollOffset + list.firstVisibleItemIndex > 0) expanded = true
    }
    var pulled by remember { mutableFloatStateOf(0f) }
    val colors = colorsOf(playing.album, playing.title)
    // Every song of the phone has an address for its art, but not every one has art: the cassette stays until it has come.
    val art = rememberAsyncImagePainter(playing.imageUrl)
    val artState by art.state.collectAsState()
    val hasArt = artState is AsyncImagePainter.State.Success
    BoxWithConstraints(Modifier.fillMaxSize().offset { androidx.compose.ui.unit.IntOffset(0, pulled.roundToInt()) }.background(palette.background)
        .pointerInput(Unit) { detectTapGestures {} }.safeDrawingPadding()) {
        val screen = maxWidth
        val large = min(screen - 48.dp, maxHeight * 0.34f)
        val cover by animateDpAsState(if (expanded) 56.dp else large, label = "cover")
        Column(Modifier.fillMaxSize()) {
            // Pulled down from the top or the cover, the player goes away.
            Column(Modifier.pointerInput(Unit) {
                detectVerticalDragGestures(
                    onDragEnd = { if (pulled > 120.dp.toPx()) close() else pulled = 0f },
                    onDragCancel = { pulled = 0f },
                ) { _, way -> pulled = (pulled + way).coerceAtLeast(0f) }
            }) {
                Row(Modifier.fillMaxWidth().height(48.dp), verticalAlignment = Alignment.CenterVertically) {
                    IconKey("down", "Close", action = close)
                    Words(playing.album ?: "Now playing", 17, weight = FontWeight.SemiBold, modifier = Modifier.weight(1f), align = TextAlign.Center)
                    Spacer(Modifier.size(44.dp))
                }
                if (!expanded) Box(Modifier.fillMaxWidth().height(large), Alignment.Center) {
                    if (hasArt) Cover(playing.imageUrl, colors, cover, 6.dp)
                    else Cassette(colors, playing.title, if (playing.duration > 0) playing.position.toFloat() / playing.duration else 0f, playing.isPlaying,
                        Modifier.size(min(screen - 32.dp, large / 0.64f), min((screen - 32.dp) * 0.64f, large)))
                }
                Row(Modifier.fillMaxWidth().padding(16.dp, 6.dp, 6.dp, 0.dp), verticalAlignment = Alignment.CenterVertically) {
                    if (expanded) Box(Modifier.padding(end = 12.dp).clickable { expanded = false }) { Cover(playing.imageUrl, colors, cover) }
                    Column(Modifier.weight(1f)) {
                        Words(playing.title, 28, weight = FontWeight.Bold)
                        Words(playing.problem ?: if (playing.isLoading) "Loading\u2026" else playing.artist ?: "Unknown artist", 17, palette.dim,
                            lines = if (playing.problem != null) 3 else 1)
                    }
                    if (expanded) {
                        IconKey(if (playing.isPlaying) "pause" else "play", if (playing.isPlaying) "Pause" else "Play", palette.accent, controls::toggle)
                        IconKey("next", "Next", action = controls::next)
                    } else {
                        IconKey("lyrics", "Lyrics", action = openLyrics)
                        IconKey(if (isFavourite) "heartFull" else "heart", "Favourite", if (isFavourite) palette.accent else palette.ink) {
                            act(Action.Favourite(controls.song() ?: return@IconKey, !isFavourite))
                        }
                    }
                }
            }
            if (!expanded) {
                SeekBar(playing, controls::seek)
                Keys(playing, controls)
            }
            Row(Modifier.fillMaxWidth().clickable { expanded = !expanded }.padding(20.dp, 10.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(if (expanded) "down" else "up", size = 18.dp)
                Words("Up next", 17, weight = FontWeight.SemiBold, modifier = Modifier.padding(start = 8.dp))
            }
            LazyColumn(Modifier.weight(1f), list) {
                itemsIndexed(upNext) { _, row -> TapeRow(row, playing.id, act) }
            }
        }
    }
}

/** The words of the song on lined paper, following it. Tap a line to go there. */
@Composable
fun Lyrics(playing: Playing, lines: List<LyricLine>, note: String?, controls: Controls, close: () -> Unit) {
    val palette = LocalPalette.current
    val list = rememberLazyListState()
    val present = lyricLineAt(lines, playing.position / 1000.0 + 0.2)
    LaunchedEffect(present, lines) {
        if (present != null && !list.isScrollInProgress) list.animateScrollToItem((present - 4).coerceAtLeast(0))
    }
    val stripes = tapeColors(colorsOf(playing.album, playing.title))
    Column(Modifier.fillMaxSize().background(palette.background).pointerInput(Unit) { detectTapGestures {} }.safeDrawingPadding()) {
        Row(Modifier.padding(12.dp, 2.dp).fillMaxWidth().background(stripes[0]).padding(start = 14.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f).padding(vertical = 8.dp)) {
                Words(playing.title, 20, stripes[2], FontWeight.Bold)
                Words(playing.artist ?: "Unknown artist", 15, stripes[2])
            }
            IconKey("down", "Close lyrics", stripes[2], close)
        }
        LazyColumn(Modifier.weight(1f).padding(horizontal = 12.dp).fillMaxWidth().background(palette.paper), list) {
            if (note != null) itemsIndexed(listOf(note)) { _, text -> Words(text, 19, palette.dim, lines = 6, family = Hand, modifier = Modifier.padding(16.dp)) }
            itemsIndexed(lines) { index, line ->
                Column(Modifier.clickable { line.time?.let { controls.seek((it * 1000).toLong()) } }) {
                    Words(line.text.ifEmpty { "\u266a" }, 21, if (index == present) palette.ink else palette.dim, lines = 4, family = Hand,
                        modifier = Modifier.fillMaxWidth().background(if (index == present) palette.marker else Color.Transparent).padding(14.dp, 3.dp))
                    Box(Modifier.fillMaxWidth().height(1.dp).background(palette.line))
                }
            }
        }
        Spacer(Modifier.height(10.dp))
        Keys(playing, controls)
        Spacer(Modifier.height(8.dp))
    }
}
