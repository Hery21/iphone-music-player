package deck.app

import android.os.SystemClock
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import deck.core.WheelMotion
import deck.core.angleBetween
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.hypot
import kotlin.math.roundToInt

enum class WheelKey(val x: Int, val y: Int, val label: String) {
    Menu(0, -1, "Menu"), Previous(-1, 0, "Previous"), Next(1, 0, "Next"), Play(0, 1, "Play or pause"), Centre(0, 0, "Choose")
}

private const val HoldTime = 600L

/** Further than this, in radians, a finger turns the wheel and does not press it. */
private const val TurnStart = 0.15

/** `hold` returns whether holding this key does anything. If not, it counts as pressed when the finger is lifted. */
@Composable
fun Wheel(size: Dp, isPlaying: Boolean, turn: (Int) -> Unit, press: (WheelKey) -> Unit, hold: (WheelKey) -> Boolean, modifier: Modifier = Modifier) {
    val palette = LocalPalette.current
    val isClassic = palette.look == Look.Classic
    val haptics = LocalHapticFeedback.current
    var down by remember { mutableStateOf<WheelKey?>(null) }
    val turnNow by rememberUpdatedState(turn)
    val pressNow by rememberUpdatedState(press)
    val holdNow by rememberUpdatedState(hold)
    val hub = size * 0.38f
    Box(modifier.size(size).clip(CircleShape).background(palette.key).pointerInput(size) {
        val middle = this.size.width / 2f
        val motion = WheelMotion()
        awaitEachGesture {
            val first = awaitFirstDown()
            first.consume()
            fun angleOf(x: Float, y: Float) = atan2((y - middle).toDouble(), (x - middle).toDouble())
            var angle = angleOf(first.position.x, first.position.y)
            var time = first.uptimeMillis
            val key = if (hypot(first.position.x - middle, first.position.y - middle) < hub.toPx() / 2) WheelKey.Centre
            // Quarters around the keys: right, below, above, left.
            else when ((angle / (PI / 2)).roundToInt()) {
                0 -> WheelKey.Next
                1 -> WheelKey.Play
                -1 -> WheelKey.Menu
                else -> WheelKey.Previous
            }
            down = key
            motion.reset()
            var turned = 0.0
            var isTurning = false
            var wasHeld = false
            var mayHold = true
            val began = SystemClock.uptimeMillis()
            while (true) {
                val event = if (mayHold && !isTurning) {
                    withTimeoutOrNull((HoldTime - (SystemClock.uptimeMillis() - began)).coerceAtLeast(1)) { awaitPointerEvent() }
                } else {
                    awaitPointerEvent()
                }
                if (event == null) {
                    mayHold = false
                    wasHeld = holdNow(key)
                    if (wasHeld) haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    continue
                }
                val change = event.changes.firstOrNull { it.id == first.id } ?: break
                change.consume()
                if (!change.pressed) {
                    if (!isTurning && !wasHeld) pressNow(key)
                    break
                }
                if (wasHeld || key == WheelKey.Centre) continue
                val now = angleOf(change.position.x, change.position.y)
                val way = angleBetween(angle, now)
                turned += way
                if (abs(turned) > TurnStart) isTurning = true
                if (isTurning) {
                    val steps = motion.steps(way, (change.uptimeMillis - time) / 1000.0)
                    if (steps != 0) {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        turnNow(steps)
                    }
                }
                angle = now
                time = change.uptimeMillis
            }
            down = null
        }
    }, Alignment.Center) {
        for (key in WheelKey.entries) {
            val away = size * 0.35f
            Box(Modifier.offset(away * key.x, away * key.y).size(if (key == WheelKey.Centre) hub else 60.dp).clip(CircleShape)
                .background(if (key == WheelKey.Centre) palette.hub else palette.wheelInk.copy(alpha = if (down == key) 0.14f else 0f))
                .alpha(if (key == WheelKey.Centre && down == key) 0.7f else 1f)
                // TalkBack presses the keys one by one.
                .semantics {
                    contentDescription = key.label
                    onClick {
                        press(key)
                        true
                    }
                }, Alignment.Center) {
                // Classic has the signs that small players had, and one for both play and pause.
                when (key) {
                    WheelKey.Menu -> Words(if (isClassic) "MENU" else "Menu", 16, palette.wheelInk, FontWeight.Bold)
                    WheelKey.Previous -> Icon(if (isClassic) "skipBack" else "previous", palette.wheelInk)
                    WheelKey.Next -> Icon(if (isClassic) "skipForward" else "next", palette.wheelInk)
                    WheelKey.Play -> Icon(if (isClassic) "playPause" else if (isPlaying) "pause" else "play", palette.wheelInk)
                    WheelKey.Centre -> Unit
                }
            }
        }
    }
}
