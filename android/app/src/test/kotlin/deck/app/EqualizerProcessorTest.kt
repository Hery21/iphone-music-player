package deck.app

import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessingPipeline
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.util.UnstableApi
import com.google.common.collect.ImmutableList
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertTrue

/** Sends sound through the equalizer as the player does. */
@OptIn(UnstableApi::class)
class EqualizerProcessorTest {
    @AfterTest fun off() {
        EqualizerProcessor.gains = List(5) { 0 }
    }

    private val tone = ShortArray(44100) { (8000 * sin(2 * PI * 60 * (it / 2) / 44100)).toInt().toShort() }

    /** In parts, with `change` called in the middle of the song. */
    private fun play(change: () -> Unit = {}): ShortArray {
        val pipeline = AudioProcessingPipeline(ImmutableList.of<AudioProcessor>(EqualizerProcessor()))
        pipeline.configure(AudioProcessor.AudioFormat(44100, 2, C.ENCODING_PCM_16BIT))
        pipeline.flush()
        val heard = mutableListOf<Short>()
        fun take() {
            while (pipeline.output.hasRemaining()) heard += pipeline.output.short
        }
        for (start in tone.indices step 2000) {
            if (start == 20000) change()
            val part = tone.copyOfRange(start, minOf(start + 2000, tone.size))
            val input = ByteBuffer.allocateDirect(part.size * 2).order(ByteOrder.nativeOrder())
            part.forEach { input.putShort(it) }
            input.flip()
            // The player also comes with nothing in its hands, to ask for what is ready.
            pipeline.queueInput(ByteBuffer.allocateDirect(0))
            while (input.hasRemaining()) {
                pipeline.queueInput(input)
                take()
            }
        }
        pipeline.queueEndOfStream()
        take()
        return heard.toShortArray()
    }

    private fun loudness(sound: ShortArray) = sqrt(sound.sumOf { it * it.toDouble() } / sound.size)

    @Test fun `leaves the sound alone while it is off`() = assertContentEquals(tone, play())

    @Test fun `changes the sound, also in the middle of a song`() {
        val before = loudness(tone)
        EqualizerProcessor.gains = listOf(-12, 0, 0, 0, 0)
        assertTrue(loudness(play()) < before * 0.7)
        EqualizerProcessor.gains = List(5) { 0 }
        val changed = play { EqualizerProcessor.gains = listOf(-12, 0, 0, 0, 0) }
        assertContentEquals(tone.copyOf(20000), changed.copyOf(20000))
        assertTrue(loudness(changed.copyOfRange(30000, 44000)) < before * 0.7)
    }
}
