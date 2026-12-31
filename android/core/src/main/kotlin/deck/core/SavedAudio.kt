package deck.core

import java.io.ByteArrayOutputStream
import java.io.OutputStream
import java.net.URI

/** Addresses of the pieces in an HLS media playlist. Throws if it is not a whole song or is protected. */
fun piecesOfPlaylist(playlist: String, address: String): List<String> {
    if (!playlist.startsWith("#EXTM3U")) throw YouTubeException("This is no playlist")
    val lines = playlist.lines().map { it.trim() }
    if (lines.any { it.startsWith("#EXT-X-KEY:") && "METHOD=NONE" !in it }) throw YouTubeException("The song is protected")
    if (lines.any { it.startsWith("#EXT-X-MAP:") }) throw YouTubeException(OtherFormat)
    if ("#EXT-X-ENDLIST" !in playlist) throw YouTubeException("The song is still being broadcast")
    val base = URI(address)
    return lines.filter { it.isNotEmpty() && !it.startsWith("#") }.map { base.resolve(it).toString() }.ifEmpty { throw YouTubeException("The playlist is empty") }
}

private const val OtherFormat = "The song has a format that cannot be saved"
private const val SamplesInFrame = 1024
private val Rates = intArrayOf(96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, 11025, 8000, 7350)

/**
 * Makes one plain .m4a file out of a song's HLS pieces. The sound stays as it is: nothing is encoded again.
 * The same as Sources/Core/PLSavedAudio.m.
 */
class SavedAudio {
    private val sound = ByteArrayOutputStream()
    private var sizes = IntArray(16384)
    private var frames = 0
    /** Profile, place of the rate in [Rates], and channels. */
    private var kind: Triple<Int, Int, Int>? = null

    val duration: Double get() = kind?.let { frames.toDouble() * SamplesInFrame / Rates[it.second] } ?: 0.0

    /** Adds a piece: AAC in ADTS frames, perhaps behind an ID3 tag. Throws if it is something else. */
    fun add(piece: ByteArray) {
        fun byte(at: Int) = piece[at].toInt() and 0xff
        var at = 0
        while (piece.size - at >= 10 && byte(at) == 'I'.code && byte(at + 1) == 'D'.code && byte(at + 2) == '3'.code) {
            val tag = (6..9).fold(0) { size, i -> size shl 7 or (byte(at + i) and 127) }
            at = minOf(piece.size, at + 10 + tag)
        }
        if (at >= piece.size) throw YouTubeException(OtherFormat)
        while (at < piece.size) {
            if (piece.size - at < 7 || byte(at) != 0xff || byte(at + 1) and 0xf6 != 0xf0) throw YouTubeException(OtherFormat)
            val header = if (byte(at + 1) and 1 != 0) 7 else 9
            val whole = byte(at + 3) and 3 shl 11 or (byte(at + 4) shl 3) or (byte(at + 5) shr 5)
            val found = Triple((byte(at + 2) shr 6) + 1, byte(at + 2) shr 2 and 15, byte(at + 2) and 1 shl 2 or (byte(at + 3) shr 6))
            // Several blocks in one frame would each need an entry of their own. YouTube does not send that.
            val isBad = whole <= header || whole > piece.size - at || found.second >= Rates.size || found.third == 0 || byte(at + 6) and 3 != 0
            if (isBad || (kind != null && kind != found)) throw YouTubeException(OtherFormat)
            kind = found
            sound.write(piece, at + header, whole - header)
            if (frames == sizes.size) sizes = sizes.copyOf(frames * 2)
            sizes[frames++] = whole - header
            at += whole
        }
    }

    // MP4 consists of boxes: a length, a type of four letters, and contents, often more boxes.

    private fun numbers(vararg values: Int) = ByteArray(values.size * 4) { (values[it / 4] ushr (24 - it % 4 * 8)).toByte() }
    private fun bytes(vararg values: Int) = ByteArray(values.size) { values[it].toByte() }

    private fun box(type: String, vararg contents: ByteArray): ByteArray {
        val length = 8 + contents.sumOf { it.size }
        val box = ByteArrayOutputStream(length)
        box.write(numbers(length))
        box.write(type.toByteArray(Charsets.ISO_8859_1))
        contents.forEach(box::write)
        return box.toByteArray()
    }

    private fun tag(type: String, kind: Int, value: ByteArray) = box(type, box("data", numbers(kind, 0), value))

    /** Says how the sound is encoded: "esds", whose contents are again nested, each with a tag and a length. */
    private fun decoderDescription(profile: Int, rateIndex: Int, channels: Int): ByteArray {
        val rate = (sound.size() * 8.0 / maxOf(duration, 0.001)).toInt()
        return box("esds", bytes(0, 0, 0, 0, 0x03, 25, 0, 0, 0, 0x04, 17, 0x40, 0x15, 0, 0, 0), numbers(rate, rate),
            bytes(0x05, 2, profile shl 3 or (rateIndex shr 1), rateIndex and 1 shl 7 or (channels shl 3), 0x06, 1, 2))
    }

    private fun header(soundStart: Int, tags: ByteArray): ByteArray {
        val (profile, rateIndex, channels) = kind!!
        val rate = Rates[rateIndex]
        val length = frames * SamplesInFrame
        val one = 0x10000
        val matrix = numbers(one, 0, 0, 0, one, 0, 0, 0, 0x40000000)
        val entry = bytes(0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, channels, 0, 16, 0, 0, 0, 0) + numbers(if (rate < 65536) rate shl 16 else 0)
        val description = box("stsd", numbers(0, 1), box("mp4a", entry, decoderDescription(profile, rateIndex, channels)))

        // All frames are in one chunk each second or so, which is what players expect.
        val inChunk = 43
        val chunks = (frames + inChunk - 1) / inChunk
        val last = frames - (chunks - 1) * inChunk
        val offsets = IntArray(chunks)
        var at = soundStart
        for (i in 0 until frames) {
            if (i % inChunk == 0) offsets[i / inChunk] = at
            at += sizes[i]
        }
        val chunkSizes = if (last == inChunk || chunks == 1) numbers(0, 1, 1, if (chunks == 1) last else inChunk, 1)
        else numbers(0, 2, 1, inChunk, 1, chunks, last, 1)
        val table = box("stbl", description, box("stts", numbers(0, 1, frames, SamplesInFrame)), box("stsc", chunkSizes),
            box("stsz", numbers(0, 0, frames), numbers(*sizes.copyOf(frames))), box("stco", numbers(0, chunks), numbers(*offsets)))
        val media = box("minf", box("smhd", numbers(0, 0)), box("dinf", box("dref", numbers(0, 1), box("url ", numbers(1)))), table)
        // 0x55c4 is "no language given".
        val track = box("trak", box("tkhd", numbers(7, 0, 0, 1, 0, length, 0, 0, 0, 0x01000000), matrix, numbers(0, 0)),
            box("mdia", box("mdhd", numbers(0, 0, 0, rate, length, 0x55c40000)), box("hdlr", numbers(0, 0), "soun".toByteArray(), ByteArray(13)), media))
        val movie = box("mvhd", numbers(0, 0, 0, rate, length, one, 0x01000000, 0, 0), matrix, numbers(0, 0, 0, 0, 0, 0, 2))
        return box("moov", movie, track, tags)
    }

    /** Writes the whole file. `cover` is a JPEG. */
    fun write(out: OutputStream, title: String?, artist: String?, album: String?, cover: ByteArray?) {
        if (frames == 0) throw YouTubeException("There is no sound")
        val list = listOfNotNull(
            title?.let { tag("\u00a9nam", 1, it.toByteArray()) }, artist?.let { tag("\u00a9ART", 1, it.toByteArray()) },
            album?.let { tag("\u00a9alb", 1, it.toByteArray()) }, cover?.let { tag("covr", 13, it) },
        )
        val tags = box("udta", box("meta", numbers(0), box("hdlr", numbers(0, 0), "mdirappl".toByteArray(), ByteArray(9)), box("ilst", *list.toTypedArray())))
        val type = box("ftyp", "M4A \u0000\u0000\u0000\u0000M4A mp42isom".toByteArray(Charsets.ISO_8859_1))
        // The header says where the sound begins, which depends on the header's own length: that does not change.
        val soundStart = type.size + header(0, tags).size + 8
        out.write(type)
        out.write(header(soundStart, tags))
        out.write(numbers(sound.size() + 8))
        out.write("mdat".toByteArray())
        sound.writeTo(out)
    }
}
