package deck.app

import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.util.UnstableApi
import deck.core.FilterBank
import java.nio.ByteBuffer
import kotlin.math.roundToInt

/** Sends the sound of any song, also of a stream, through the equalizer. While it is off, the sound passes unchanged. */
@OptIn(UnstableApi::class)
class EqualizerProcessor : BaseAudioProcessor() {
    companion object {
        /** Decibels for each band. A new list is taken up at once, also in the middle of a song. */
        @Volatile var gains: List<Int> = List(5) { 0 }
    }

    private var used: List<Int>? = null
    private var bank: FilterBank? = null

    override fun onConfigure(format: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
        if (format.encoding != C.ENCODING_PCM_16BIT) throw AudioProcessor.UnhandledAudioFormatException(format)
        return format
    }

    override fun queueInput(input: ByteBuffer) {
        // Without this, the empty buffer that stands for "nothing" would be copied into itself, which is an error.
        if (!input.hasRemaining()) return
        val output = replaceOutputBuffer(input.remaining())
        val gains = gains
        if (gains !== used) {
            val before = bank
            used = gains
            bank = if (gains.all { it == 0 }) null else FilterBank(gains, inputAudioFormat.sampleRate.toDouble(), inputAudioFormat.channelCount)
            if (before != null) bank?.continueFrom(before)
        }
        val bank = bank
        if (bank == null) {
            output.put(input)
        } else {
            val channels = inputAudioFormat.channelCount
            var channel = 0
            while (input.remaining() >= 2) {
                val sample = bank.process(input.short / 32768.0, channel)
                output.putShort((sample * 32768).roundToInt().coerceIn(-32768, 32767).toShort())
                channel = (channel + 1) % channels
            }
        }
        output.flip()
    }

    override fun onFlush() {
        // The format may be another one now.
        used = null
        bank = null
    }

    override fun onReset() = onFlush()
}
