package deck.app

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.drag
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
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
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import coil3.compose.AsyncImage
import deck.core.Action
import deck.core.Button
import deck.core.Equalizer
import deck.core.Row as PageRow
import deck.core.RowKind
import deck.core.numberOfName
import kotlin.math.abs
import kotlin.math.roundToInt

private val Sunsets = listOf(listOf(0xf2684a, 0xffd23f, 0xfff3d6), listOf(0x7ec8e3, 0x1f55d6, 0xffffff), listOf(0xf7b7cf, 0xa3245c, 0xfff0f5),
    listOf(0xb9e3c6, 0x1b6b50, 0xfffbe6)).map { colors -> colors.map { Color(0xFF000000 or it.toLong()) } }

/** Stands for a missing cover in Wheel and Classic. */
@Composable
private fun Sunset(number: UInt) = Canvas(Modifier.fillMaxSize()) {
    val (sky, sun, wave) = Sunsets[(number % 4u).toInt()]
    scale(size.width / 100, pivot = Offset.Zero) {
        drawRect(sky, size = Size(100f, 100f))
        drawCircle(sun, 27f, Offset(62f, 42f))
        for ((y, height, color) in listOf(Triple(70f, 16f, wave), Triple(84f, 14f, sun))) {
            drawPath(Path().apply {
                moveTo(0f, y)
                quadraticTo(25f, y - height, 50f, y)
                quadraticTo(75f, y + height, 100f, y)
                lineTo(100f, 100f)
                lineTo(0f, 100f)
                close()
            }, color)
        }
    }
}

/** A cover, over the stripes of its cassette, which stand for a missing one. */
@Composable
fun Cover(url: String?, colors: UInt, size: Dp, corner: Dp = 4.dp) = Box(Modifier.size(size).clip(RoundedCornerShape(corner))) {
    val stripes = tapeColors(colors)
    if (LocalPalette.current.look != Look.Tape) Sunset(colors) else Column(Modifier.fillMaxSize()) {
        Box(Modifier.fillMaxWidth().weight(0.34f).background(stripes[0]))
        Box(Modifier.fillMaxWidth().weight(0.26f).background(stripes[1]))
        Box(Modifier.fillMaxWidth().weight(0.4f).background(stripes[2]))
    }
    AsyncImage(url, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
}

/** Draws any row of a page. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun TapeRow(row: PageRow, playing: String?, act: (Action) -> Unit) {
    val palette = LocalPalette.current
    val press = Modifier.combinedClickable(onClick = { row.action?.let(act) }, onLongClick = row.hold?.let { { act(it) } })
    when (row.kind) {
        RowKind.Note -> Words(row.title, 17, palette.dim, lines = 8, modifier = Modifier.padding(16.dp, 14.dp))
        RowKind.Choice -> Column(Modifier.padding(16.dp, 8.dp)) {
            Words(row.title, 17, palette.dim, FontWeight.SemiBold)
            Row(Modifier.padding(top = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.choices.forEachIndexed { index, (name, action) ->
                    val on = index == row.choice
                    Box(Modifier.weight(1f).height(46.dp).clip(RoundedCornerShape(4.dp)).background(if (on) palette.accent else palette.key)
                        .clickable { act(action) }, Alignment.Center) { Words(name, 17, if (on) palette.accentInk else palette.ink, FontWeight.SemiBold) }
                }
            }
        }
        RowKind.Equalizer -> Faders(Modifier.padding(horizontal = 12.dp), act)
        // A cassette's spine, with a handwritten label.
        RowKind.List -> {
            val colors = tapeColors(row.colors)
            Row(Modifier.padding(10.dp, 0.dp, 10.dp, 7.dp).fillMaxWidth().height(58.dp).clip(RoundedCornerShape(5.dp)).background(colors[0]).then(press),
                verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.width(14.dp).fillMaxHeight().background(colors[1]))
                Box(Modifier.width(7.dp).fillMaxHeight().background(colors[2]))
                Box(Modifier.weight(1f).padding(9.dp, 8.dp).fillMaxHeight().clip(RoundedCornerShape(3.dp)).background(Color(0xFFFFFDF5)).padding(horizontal = 14.dp),
                    Alignment.CenterStart) { Words(row.title, 21, Color(0xFF2b2540), family = Hand) }
                if (row.imageUrl != null) {
                    Box(Modifier.padding(end = 8.dp)) { Cover(row.imageUrl, row.colors, 40.dp) }
                } else {
                    Column(Modifier.width(48.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Words(row.value ?: "", 20, colors[2], FontWeight.Bold)
                        Words(if (row.value == "1") "song" else "songs", 13, colors[2], FontWeight.SemiBold)
                    }
                }
            }
        }
        RowKind.Song, RowKind.Action -> Column(press) {
            Row(Modifier.fillMaxWidth().height(if (row.kind == RowKind.Song) 56.dp else 50.dp).padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                val song = row.song
                if (song != null) Cover(Store.coverOf(song), row.colors, 40.dp)
                else Box(Modifier.size(36.dp), Alignment.Center) { Icon(row.icon ?: "songs", palette.accent) }
                Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                    Words(row.title, 19, if (song != null && song.id == playing) palette.accent else palette.ink, FontWeight.SemiBold)
                    if (row.kind == RowKind.Song) Words(row.detail ?: "Unknown artist", 15, palette.dim)
                }
                val button = row.button
                if (button != null) RowButton(button, act) else row.value?.let { Words(it, 15, palette.dim, align = TextAlign.End) }
            }
            Box(Modifier.padding(start = 16.dp).fillMaxWidth().height(1.dp).background(palette.line))
        }
    }
}

@Composable
fun RowButton(button: Button, act: (Action) -> Unit, color: Color = LocalPalette.current.ink) = Box(
    Modifier.size(44.dp).then(button.action?.let { Modifier.clickable { act(it) } } ?: Modifier), Alignment.Center,
) { Icon(button.icon, if (button.action != null) color else LocalPalette.current.accent, 20.dp, button.name) }

/** The faders of the equalizer. */
@Composable
fun Faders(modifier: Modifier, act: (Action) -> Unit) {
    val palette = LocalPalette.current
    var gains by remember(Store.equalizer) { mutableStateOf(Store.equalizer) }
    Row(modifier.fillMaxWidth().height(200.dp)) {
        Equalizer.bandNames.forEachIndexed { band, name ->
            Column(Modifier.weight(1f).fillMaxHeight(), horizontalAlignment = Alignment.CenterHorizontally) {
                val gain = gains[band]
                Words(if (gain > 0) "+$gain" else "$gain", 14, weight = FontWeight.SemiBold)
                Canvas(Modifier.weight(1f).fillMaxWidth().semantics { contentDescription = "$name hertz" }.pointerInput(band) {
                    fun set(y: Float) {
                        val new = ((0.5f - y / size.height) * 2 * Equalizer.maxGain).roundToInt().coerceIn(-Equalizer.maxGain, Equalizer.maxGain)
                        gains = gains.toMutableList().also { it[band] = new }
                        // Heard at once, and kept when the finger is lifted.
                        EqualizerProcessor.gains = gains
                    }
                    awaitEachGesture {
                        val down = awaitFirstDown()
                        down.consume()
                        set(down.position.y)
                        drag(down.id) {
                            it.consume()
                            set(it.position.y)
                        }
                        act(Action.SetEqualizer(gains))
                    }
                }) {
                    val x = size.width / 2
                    val middle = size.height / 2
                    val y = middle - gain.toFloat() / Equalizer.maxGain * middle * 0.94f
                    val wide = 6.dp.toPx()
                    drawRoundRect(palette.line, Offset(x - wide / 2, 0f), Size(wide, size.height), CornerRadius(wide))
                    drawRect(palette.line, Offset(x - 2 * wide, middle - 1), Size(4 * wide, 3f))
                    drawRect(palette.accent, Offset(x - wide / 2, minOf(y, middle)), Size(wide, abs(y - middle)))
                    drawRoundRect(palette.ink, Offset(x - 2.5f * wide, y - 1.2f * wide), Size(5 * wide, 2.4f * wide), CornerRadius(wide * 0.7f))
                }
                Words(name, 14, palette.dim, FontWeight.SemiBold)
            }
        }
    }
}

/** The cassette's colours of a song: an album's songs have the same. */
fun colorsOf(album: String?, title: String) = numberOfName(album ?: title)
