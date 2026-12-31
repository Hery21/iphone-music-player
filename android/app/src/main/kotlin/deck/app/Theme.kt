package deck.app

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** The three looks, as Settings counts them. */
object Look {
    const val Tape = 0
    const val Wheel = 1
    const val Classic = 2
}

/** The colours of one look, dark or light: the same as on the iPhone. */
class Palette(
    val background: Color, val ink: Color, val dim: Color, val line: Color, val accent: Color, val accentInk: Color,
    val key: Color, val edge: Color, val paper: Color, val marker: Color,
    val look: Int = Look.Tape, val family: FontFamily = Barlow,
    /** The looks with a wheel: what is written on it, its middle, filters not chosen, and what lies behind the chosen row. */
    val wheelInk: Color = ink, val hub: Color = accent, val chip: Color = key, val selection: Brush = SolidColor(accent),
) {
    companion object {
        private fun rgb(value: Long) = Color(0xFF000000 or value)

        fun of(look: Int, isLight: Boolean) = when (look) {
            Look.Wheel -> if (isLight) WheelLight else WheelDark
            Look.Classic -> if (isLight) ClassicLight else ClassicDark
            else -> if (isLight) Light else Dark
        }

        private fun wheel(ink: Long, dim: Long, line: Long, background: Long, accent: Long, accentInk: Long, key: Long, edge: Long, paper: Long, wheelInk: Long) =
            Palette(rgb(background), rgb(ink), rgb(dim), rgb(line), rgb(accent), rgb(accentInk), rgb(key), rgb(edge), rgb(paper), Color.Transparent,
                Look.Wheel, Archivo, rgb(wheelInk))
        private val WheelDark = wheel(0xffffff, 0xa9b9e3, 0x22315f, 0x1b2f63, 0xffd23f, 0x1a2140, 0x2b4487, 0x0a122b, 0x0d1836, 0xffffff)
        private val WheelLight = wheel(0x10204a, 0x4a5d92, 0xc9d8f6, 0xffffff, 0x1f55d6, 0xffffff, 0xdbe7fd, 0xb9caec, 0xe9f1fe, 0x1b3f9e)

        private fun classic(background: Long, ink: Long, dim: Long, line: Long, accent: Long, key: Long, paper: Long, wheelInk: Long, hub: Long) =
            Palette(rgb(background), rgb(ink), rgb(dim), rgb(line), rgb(accent), Color.White, rgb(key), Color.Black, rgb(paper), Color.Transparent,
                Look.Classic, FontFamily.Default, rgb(wheelInk), rgb(hub), rgb(line),
                Brush.verticalGradient(listOf(rgb(0x5fcdf5), rgb(0x2f74cc), rgb(0x2a66bd))))
        private val ClassicDark = classic(0x000000, 0xffffff, 0xa5a5ab, 0x36363a, 0x4a90e2, 0x000000, 0x000000, 0xc9c9cd, 0x2c2c2e)
        private val ClassicLight = classic(0xc9cbd0, 0x000000, 0x5c5c61, 0xd8dade, 0x1f62c4, 0xe1e3e7, 0xffffff, 0x65676d, 0xf6f6f8)

        private fun of(vararg rgb: Long) = rgb.map { Color(0xFF000000 or it) }.let {
            Palette(it[0], it[1], it[2], it[3], it[4], it[5], it[6], it[7], it[8], it[9])
        }
        val Dark = of(0x1d1a2b, 0xf6f1ff, 0xb3a9cf, 0x37304f, 0xff9f5a, 0x2b1405, 0x3b3356, 0x110f1b, 0x2a2540, 0x6b3550)
        val Light = of(0xf3f5fb, 0x221c38, 0x5d5578, 0xd3d5e6, 0xc2410c, 0xffffff, 0xffffff, 0xb5b8cf, 0xffffff, 0xffe0a3)
    }
}

val LocalPalette = compositionLocalOf { Palette.Dark }

val Barlow = FontFamily(Font(R.font.barlow_medium, FontWeight.Medium), Font(R.font.barlow_semibold, FontWeight.SemiBold), Font(R.font.barlow_bold, FontWeight.Bold))
val Archivo = FontFamily(Font(R.font.archivo_medium, FontWeight.Medium), Font(R.font.archivo_semibold, FontWeight.SemiBold), Font(R.font.archivo_bold, FontWeight.Bold))
val Hand = FontFamily(Font(R.font.patrick_hand))

@Composable
fun Words(
    text: String, size: Int, color: Color = LocalPalette.current.ink, weight: FontWeight = FontWeight.Medium, modifier: Modifier = Modifier,
    lines: Int = 1, family: FontFamily = LocalPalette.current.family, align: TextAlign = TextAlign.Start,
) = BasicText(text, modifier, TextStyle(color = color, fontSize = size.sp, fontWeight = weight, fontFamily = family, textAlign = align),
    maxLines = lines, overflow = TextOverflow.Ellipsis)

/** The three colours of a cassette's stripes. The same name always has the same ones, also on the iPhone. */
private val TapeColors = listOf(
    Triple(0xf2684a, 0xffd166, 0x2b1d4e), Triple(0x2f9fd0, 0xe8f7ff, 0x0f2f57), Triple(0xffd166, 0xf2684a, 0x3b2205),
    Triple(0x4fb286, 0xfff3c9, 0x0d3a2b), Triple(0xe889b5, 0xfff0f6, 0x4d1435), Triple(0x8f7bea, 0xffe08a, 0x1f1450),
).map { (a, b, c) -> listOf(a, b, c).map { Color(0xFF000000 or it.toLong()) } }

fun tapeColors(number: UInt) = TapeColors[(number % 6u).toInt()]

/** Drawn on 24 x 24 points: M, L, Q, C and Z as in SVG, O a circle, R a rounded rectangle, F at the start means filled. From PLDrawing.m. */
private const val Heart = "M 12 20 C 12 20 3 14.5 3 8.7 C 3 4.2 9 2.5 12 6.5 C 15 2.5 21 4.2 21 8.7 C 21 14.5 12 20 12 20 Z"
private const val RepeatPath = "M 4 11 L 4 8 Q 4 6 6 6 L 20 6 M 17 3 L 20 6 L 17 9 M 20 13 L 20 16 Q 20 18 18 18 L 4 18 M 7 21 L 4 18 L 7 15"
private val Icons = mapOf(
    "songs" to "M 9 18 L 9 5 L 20 3 L 20 16 O 6 18 3 O 17 16 3",
    "lists" to "R 2 5 20 14 2 O 8 12 2.4 O 16 12 2.4 M 8 19 L 9.5 16 L 14.5 16 L 16 19",
    "search" to "O 10.5 10.5 6.5 M 15.5 15.5 L 21 21",
    "gear" to "O 12 12 3.2 M 12 2.5 L 12 5.5 M 12 18.5 L 12 21.5 M 2.5 12 L 5.5 12 M 18.5 12 L 21.5 12 M 5.3 5.3 L 7.4 7.4 M 16.6 16.6 L 18.7 18.7 M 18.7 5.3 L 16.6 7.4 M 7.4 16.6 L 5.3 18.7",
    "pause" to "F M 6 5 L 10 5 L 10 19 L 6 19 Z M 14 5 L 18 5 L 18 19 L 14 19 Z",
    "play" to "F M 7 4 L 20 12 L 7 20 Z",
    "previous" to "F M 20 5 L 10 12 L 20 19 Z M 4 5 L 7 5 L 7 19 L 4 19 Z",
    "next" to "F M 4 5 L 14 12 L 4 19 Z M 17 5 L 20 5 L 20 19 L 17 19 Z",
    "skipBack" to "F M 2 6 L 4.5 6 L 4.5 18 L 2 18 Z M 13 6 L 5 12 L 13 18 Z M 22 6 L 14 12 L 22 18 Z",
    "skipForward" to "F M 22 6 L 19.5 6 L 19.5 18 L 22 18 Z M 11 6 L 19 12 L 11 18 Z M 2 6 L 10 12 L 2 18 Z",
    "playPause" to "F M 2 6 L 11 12 L 2 18 Z M 13.5 6 L 16.5 6 L 16.5 18 L 13.5 18 Z M 19 6 L 22 6 L 22 18 L 19 18 Z",
    "save" to "M 12 4 L 12 15 M 7 11 L 12 16 L 17 11 M 5 20 L 19 20",
    "close" to "M 6 6 L 18 18 M 18 6 L 6 18",
    "share" to "M 12 15 L 12 3 M 8 7 L 12 3 L 16 7 M 6 11 L 5 11 L 5 21 L 19 21 L 19 11 L 18 11",
    "faders" to "M 6 4 L 6 9 M 6 13 L 6 20 M 12 4 L 12 13 M 12 17 L 12 20 M 18 4 L 18 7 M 18 11 L 18 20 M 3.5 11 L 8.5 11 M 9.5 15 L 14.5 15 M 15.5 9 L 20.5 9",
    "forward" to "M 9 5 L 16 12 L 9 19",
    "shuffle" to "M 3 6 L 7 6 L 17 18 L 21 18 M 3 18 L 7 18 L 10 14.4 M 14 9.6 L 17 6 L 21 6 M 18 3 L 21 6 L 18 9 M 18 15 L 21 18 L 18 21",
    "repeat" to RepeatPath,
    "repeatOne" to "$RepeatPath M 10.8 10.4 L 12.4 9.6 L 12.4 14.4",
    "lyrics" to "M 4 5 L 20 5 L 20 16 L 11 16 L 7 20 L 7 16 L 4 16 Z M 8 9 L 16 9 M 8 12.5 L 13 12.5",
    "queue" to "M 3 6 L 21 6 M 3 12 L 15 12 M 3 18 L 11 18 M 17 14 L 22 17 L 17 20 Z",
    "down" to "M 5 9 L 12 16 L 19 9",
    "up" to "M 5 15 L 12 8 L 19 15",
    "back" to "M 15 5 L 8 12 L 15 19",
    "check" to "M 5 12.5 L 9.5 17 L 19 7.5",
    "heart" to Heart,
    "heartFull" to "F $Heart",
    "plus" to "M 12 5 L 12 19 M 5 12 L 19 12",
    "clock" to "O 12 12 8.5 M 12 7 L 12 12 L 15.5 14",
    "trash" to "M 4 7 L 20 7 M 9 7 L 9 4 L 15 4 L 15 7 M 6.5 7 L 7.5 20 L 16.5 20 L 17.5 7",
    "pen" to "M 4 20 L 5 16 L 16 5 L 19 8 L 8 19 Z",
    "person" to "O 12 8 4 M 4 20 Q 4 14.5 12 14.5 Q 20 14.5 20 20",
)

private fun pathOf(text: String): Pair<Path, Boolean> {
    val path = Path()
    val parts = text.split(' ')
    var at = 0
    var filled = false
    fun number() = parts[at++].toFloat()
    while (at < parts.size) {
        when (parts[at++]) {
            "F" -> filled = true
            "M" -> path.moveTo(number(), number())
            "L" -> path.lineTo(number(), number())
            "Q" -> path.quadraticTo(number(), number(), number(), number())
            "C" -> path.cubicTo(number(), number(), number(), number(), number(), number())
            "Z" -> path.close()
            "O" -> {
                val x = number()
                val y = number()
                val radius = number()
                path.addOval(Rect(x - radius, y - radius, x + radius, y + radius))
            }
            "R" -> {
                val x = number()
                val y = number()
                val width = number()
                val height = number()
                val corner = number()
                path.addRoundRect(RoundRect(x, y, x + width, y + height, CornerRadius(corner)))
            }
        }
    }
    return path to filled
}

@Composable
fun Icon(name: String, color: Color = LocalPalette.current.ink, size: Dp = 22.dp, description: String? = null) {
    val (path, filled) = remember(name) { pathOf(Icons.getValue(name)) }
    Canvas(Modifier.size(size).semantics { if (description != null) contentDescription = description }) {
        scale(this.size.width / 24f, pivot = androidx.compose.ui.geometry.Offset.Zero) {
            drawPath(path, color, style = if (filled) Fill else Stroke(2f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        }
    }
}
