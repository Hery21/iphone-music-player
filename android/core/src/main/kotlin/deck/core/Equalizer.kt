package deck.core

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.log10
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/** An equalizer with five bands. The same as Sources/Core/PLEqualizer.m. */
object Equalizer {
    /** In hertz. The lowest and highest band also change everything below and above. */
    val frequencies = listOf(60.0, 230.0, 910.0, 3600.0, 14000.0)
    val bandNames = listOf("60", "230", "910", "3.6k", "14k")
    const val maxGain = 12

    val presets = listOf(
        "Off" to listOf(0, 0, 0, 0, 0), "More bass" to listOf(7, 4, 0, 0, 0), "Less bass" to listOf(-7, -4, 0, 0, 0),
        "More treble" to listOf(0, 0, 0, 4, 7), "Voices" to listOf(-4, 0, 4, 4, 0), "Rock" to listOf(5, 2, -2, 2, 5),
        "Electronic" to listOf(6, 3, -2, 1, 4), "Quiet listening" to listOf(6, 2, 0, 2, 5), "Small speaker" to listOf(-6, 3, 4, 3, 1),
    )

    /** The name of the preset with these gains, or "Custom". */
    fun nameOf(gains: List<Int>) = presets.firstOrNull { it.second == gains }?.first ?: "Custom"
}

/** Changes sound. It makes nothing new while it works, because it runs on the thread that feeds the loudspeaker. */
class FilterBank(gains: List<Int>, private val sampleRate: Double, private val channels: Int) {
    private val factors = Array(gains.size) { band(it, gains[it].toDouble()) }
    private val memory = DoubleArray(channels * gains.size * 2)

    /** Makes everything quieter by as much as the loudest frequency is raised, so that nothing is distorted. */
    val volume: Double = 10.0.pow(-generateSequence(20.0) { it * 1.2 }.takeWhile { it < sampleRate * 0.45 }.maxOf { maxOf(0.0, gain(it)) } / 20)

    // The usual formulas for such filters, from Robert Bristow-Johnson's "Audio EQ Cookbook".
    private fun band(band: Int, gain: Double): DoubleArray {
        val frequency = Equalizer.frequencies[band]
        if (gain == 0.0 || frequency > sampleRate * 0.45) return doubleArrayOf(1.0, 0.0, 0.0, 0.0, 0.0)
        val a = 10.0.pow(gain / 40)
        val angle = 2 * PI * frequency / sampleRate
        val c = cos(angle)
        val s = sin(angle)
        if (band == 0 || band == Equalizer.frequencies.lastIndex) {
            // Everything below the lowest, or above the highest band.
            val side = if (band == 0) 1 else -1
            val slope = 2 * sqrt(a) * s / 2 * sqrt(2.0)
            val a0 = (a + 1) + side * (a - 1) * c + slope
            return doubleArrayOf(
                a * ((a + 1) - side * (a - 1) * c + slope) / a0, side * 2 * a * ((a - 1) - side * (a + 1) * c) / a0,
                a * ((a + 1) - side * (a - 1) * c - slope) / a0, side * -2 * ((a - 1) + side * (a + 1) * c) / a0,
                ((a + 1) + side * (a - 1) * c - slope) / a0,
            )
        }
        val width = s / (2 * 0.8) // Each band reaches about to its neighbours.
        val a0 = 1 + width / a
        return doubleArrayOf((1 + width * a) / a0, -2 * c / a0, (1 - width * a) / a0, -2 * c / a0, (1 - width / a) / a0)
    }

    /** How much a frequency is raised, in decibels, without [volume]. */
    fun gain(frequency: Double): Double {
        val angle = 2 * PI * frequency / sampleRate
        return factors.sumOf { f ->
            val up = (f[0] + f[1] * cos(angle) + f[2] * cos(2 * angle)).pow(2) + (f[1] * sin(angle) + f[2] * sin(2 * angle)).pow(2)
            val down = (1 + f[3] * cos(angle) + f[4] * cos(2 * angle)).pow(2) + (f[3] * sin(angle) + f[4] * sin(2 * angle)).pow(2)
            10 * log10(up / down)
        }
    }

    fun process(sample: Double, channel: Int): Double {
        var value = sample * volume
        for (band in factors.indices) {
            val f = factors[band]
            if (f[0] == 1.0 && f[1] == 0.0 && f[3] == 0.0) continue // This band changes nothing.
            val at = (channel * factors.size + band) * 2
            val out = f[0] * value + memory[at]
            val first = f[1] * value - f[3] * out + memory[at + 1]
            val second = f[2] * value - f[4] * out
            // Numbers next to nothing, after the sound has ended, would be very slow to compute with.
            memory[at] = if (abs(first) < 1e-15) 0.0 else first
            memory[at + 1] = if (abs(second) < 1e-15) 0.0 else second
            value = out
        }
        return value
    }

    /** Goes on from the sound that another one has worked on, so that a new setting makes no click. */
    fun continueFrom(other: FilterBank) {
        if (other.memory.size == memory.size) other.memory.copyInto(memory)
    }

    /** Forgets the sound before, for a new song or after moving within it. */
    fun reset() = memory.fill(0.0)
}
