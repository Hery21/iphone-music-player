package deck.app

import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import androidx.compose.ui.zIndex
import deck.core.Row
import deck.core.placeOfCover
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlinx.coroutines.launch

/** The part of a cover that is reflected on the ground, and how many covers are drawn at each side. */
private const val Reflected = 0.2f
private const val Sides = 5

/** Albums as a row of covers to leaf through. The one in the middle faces the user. */
@Composable
fun CoverFlow(rows: List<Row>, selected: Int, ground: Color, select: (Int) -> Unit, open: (Int) -> Unit, modifier: Modifier = Modifier) {
    val palette = LocalPalette.current
    val last = rows.lastIndex
    val position = remember { Animatable(selected.toFloat()) }
    val scope = rememberCoroutineScope()
    LaunchedEffect(selected) { position.animateTo(selected.toFloat()) }
    val present = rememberUpdatedState(selected)
    BoxWithConstraints(modifier.fillMaxSize().background(ground).clipToBounds()) {
        val size = min(maxWidth * 0.56f, (maxHeight - 62.dp) / (1 + Reflected))
        val pixels = with(LocalDensity.current) { size.toPx() }
        val step = pixels * 0.6f
        val top = (maxHeight - size * (1 + Reflected) - 50.dp) / 2
        Box(Modifier.fillMaxSize()
            .draggable(rememberDraggableState { way ->
                scope.launch { position.snapTo((position.value - way / step).coerceIn(0f, last.toFloat())) }
            }, Orientation.Horizontal, onDragStopped = { speed ->
                // Stops with a cover in the middle, further on after a quick throw.
                val target = (position.value - speed / step * 0.25f).roundToInt().coerceIn(0, last)
                select(target)
                position.animateTo(target.toFloat())
            })
            .pointerInput(last, pixels) {
                detectTapGestures {
                    val way = it.x - this.size.width / 2
                    if (abs(way) <= pixels / 2) open(present.value) else select((present.value + if (way > 0) 1 else -1).coerceIn(0, last))
                }
            }, Alignment.TopCenter) {
            val middle = position.value.roundToInt()
            for (index in maxOf(0, middle - Sides)..minOf(last, middle + Sides)) key(index) {
                val distance = index - position.value
                val place = placeOfCover(distance.toDouble())
                // As far away as the depth says, seen from 3.2 covers in front.
                val far = (3.2 / (3.2 - place.depth)).toFloat()
                Column(Modifier.offset(y = top).zIndex(-abs(distance)).graphicsLayer {
                    // Each cover is seen from straight in front of itself, so those at the sides are moved up to the middle one.
                    translationX = ((place.x * far - 0.06 * distance.coerceIn(-1f, 1f)) * pixels).toFloat()
                    rotationY = (place.angle * 180 / PI).toFloat()
                    scaleX = far
                    scaleY = far
                    // Android counts in inches of 72 pixels.
                    cameraDistance = 3.2f * pixels / 72
                    transformOrigin = TransformOrigin(0.5f, 0.5f / (1 + Reflected))
                }.size(size, size * (1 + Reflected))) {
                    val row = rows[index]
                    Cover(row.song?.let(Store::coverOf), row.colors, size, 0.dp)
                    Box(Modifier.fillMaxWidth().height(size * Reflected).clipToBounds()) {
                        Box(Modifier.wrapContentHeight(Alignment.Top, unbounded = true).graphicsLayer { scaleY = -1f }) { Cover(row.song?.let(Store::coverOf), row.colors, size, 0.dp) }
                        Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(ground.copy(alpha = 0.6f), ground))))
                    }
                }
            }
        }
        val row = rows[position.value.roundToInt().coerceIn(0, last)]
        Column(Modifier.offset(y = top + size * (1 + Reflected)).fillMaxWidth().padding(horizontal = 12.dp)) {
            Words(row.title, 18, weight = FontWeight.Bold, modifier = Modifier.fillMaxWidth(), align = TextAlign.Center)
            Words(row.detail ?: "", 15, palette.dim, modifier = Modifier.fillMaxWidth(), align = TextAlign.Center)
        }
    }
}
