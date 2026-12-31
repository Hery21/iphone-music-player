package deck.core

import kotlin.math.abs
import kotlin.math.roundToInt

/** Whole files are measured a little off, because of their headers: 255.7 is meant to be 256. */
private fun kilobits(bitsPerSecond: Double): Int {
    val kilobits = bitsPerSecond / 1000
    return listOf(96, 128, 160, 192, 224, 256, 320).firstOrNull { abs(kilobits - it) <= it * 0.015 } ?: kilobits.roundToInt()
}

/** Such as "Lossless 16-bit/44.1 kHz" or "AAC 256 kbps". `mime` is Android's name of the format. 0 stands for what is not known. */
fun qualityText(mime: String?, bitsPerSecond: Double, sampleRate: Int, bitsPerSample: Int): String? {
    val name = when (mime?.lowercase()) {
        "audio/flac", "audio/alac", "audio/raw", "audio/wav", "audio/x-wav" -> {
            val rate = if (sampleRate > 0) "${(sampleRate / 1000.0).toString().removeSuffix(".0")} kHz" else null
            val parts = listOfNotNull(if (bitsPerSample > 0) "$bitsPerSample-bit" else null, rate)
            return if (parts.isEmpty()) "Lossless" else "Lossless " + parts.joinToString("/")
        }
        "audio/mp4a-latm" -> "AAC"
        "audio/mpeg" -> "MP3"
        "audio/opus" -> "Opus"
        "audio/vorbis" -> "Vorbis"
        "audio/ac3" -> "AC-3"
        else -> return null
    }
    return if (bitsPerSecond < 1000) name else "$name ${kilobits(bitsPerSecond)} kbps"
}
