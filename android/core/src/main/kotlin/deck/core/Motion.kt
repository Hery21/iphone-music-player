package deck.core

import kotlin.math.IEEErem
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sqrt
import kotlin.math.truncate

/** How the cassette, the wheel and the row of covers move. The same as Sources/Core/PLMotion.m. */

/** The radius of the tape on a reel that holds `amount` of it, from 0 to 1. The tape's side stays the same size in all. */
fun reelRadius(amount: Double, empty: Double, full: Double): Double =
    sqrt(empty * empty + amount.coerceIn(0.0, 1.0) * (full * full - empty * empty))

/** The change from one angle to another, the short way round, in radians. */
fun angleBetween(from: Double, to: Double): Double = (to - from).IEEErem(2 * PI)

/** Where a cover stands: to the side and in depth, in widths of a cover, and turned about its upright axis, in radians. */
data class CoverPlace(val x: Double, val depth: Double, val angle: Double)

/** `distance` is how many covers it is from the middle, negative at the left. */
fun placeOfCover(distance: Double): CoverPlace {
    val turned = distance.coerceIn(-1.0, 1.0)
    return CoverPlace(turned * 0.86 + (distance - turned) * 0.27, abs(turned) * -0.45, -turned * 1.13)
}

/** Turns the movement of a finger on the wheel into steps in a list. */
class WheelMotion {
    private var rest = 0.0
    private var speed = 0.0

    /** Forget the last movement: a finger was put down. */
    fun reset() {
        rest = 0.0
        speed = 0.0
    }

    /** The steps for a turn by `angle` radians within `seconds`. Turning fast makes them larger, for long lists. */
    fun steps(angle: Double, seconds: Double): Int {
        // Turned the other way: begin afresh, or the first movement back would have no effect.
        if (rest * angle < 0) reset()
        speed = speed * 0.7 + abs(angle) / (2 * PI) / maxOf(seconds, 0.001) * 0.3
        // One to one up to a turn each second, then up to 12 times as far.
        rest += angle * (1 + (speed - 1) * 5).coerceIn(1.0, 12.0)
        val steps = truncate(rest / AngleOfStep)
        rest -= steps * AngleOfStep
        return steps.toInt()
    }

    private companion object {
        /** A step for each 20 degrees: 18 songs for a slow full turn. */
        const val AngleOfStep = PI / 9
    }
}
