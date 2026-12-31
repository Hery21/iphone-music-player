package deck.core

import java.io.ByteArrayOutputStream
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.log10
import kotlin.math.sin
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

class SoundTest {
    private fun pieces(playlist: String) = piecesOfPlaylist(playlist, "https://m.test/a/list.m3u8")
    private fun problem(playlist: String) = assertFailsWith<YouTubeException> { pieces(playlist) }.message

    @Test fun `reads playlists`() {
        assertEquals(listOf("https://m.test/a/1.aac", "https://n.test/2.aac"),
            pieces("#EXTM3U\r\n#EXTINF:5.0,\r\n1.aac\r\n#EXTINF:5,\nhttps://n.test/2.aac\n#EXT-X-ENDLIST\n"))
        assertEquals("The song is still being broadcast", problem("#EXTM3U\n#EXTINF:5,\n1.aac\n"))
        assertEquals("The song is protected", problem("#EXTM3U\n#EXT-X-KEY:METHOD=AES-128,URI=\"k\"\n1.aac\n#EXT-X-ENDLIST"))
        assertEquals("The playlist is empty", problem("#EXTM3U\n#EXT-X-ENDLIST"))
        assertEquals("This is no playlist", problem("<html>"))
    }

    /** A frame of AAC-LC, 44.1 kHz, stereo, whose contents are `count` times the letter "x". */
    private fun frame(count: Int): ByteArray {
        val length = count + 7
        val header = intArrayOf(0xff, 0xf1, 0x50, 0x80 or (length shr 11), length shr 3, length shl 5 or 0x1f, 0xfc)
        return ByteArray(7) { header[it].toByte() } + ByteArray(count) { 'x'.code.toByte() }
    }

    private val tag = "ID3\u0004\u0000\u0000\u0000\u0000\u0000\u0003tag".toByteArray(Charsets.ISO_8859_1)
    private fun piece(frames: Int) = (0 until frames).fold(tag) { piece, i -> piece + frame(20 + i) }

    private fun place(file: ByteArray, name: String): Int = String(file, Charsets.ISO_8859_1).indexOf(name) + 4
    private fun number(file: ByteArray, name: String, skip: Int): Int = (0..3).fold(0) { n, i -> n shl 8 or (file[place(file, name) + skip + i].toInt() and 0xff) }

    @Test fun `joins pieces`() {
        val audio = SavedAudio()
        assertFailsWith<YouTubeException> { audio.write(ByteArrayOutputStream(), null, null, null, null) }
        audio.add(piece(50))
        audio.add(piece(50))
        assertTrue(audio.duration > 2.32 && audio.duration < 2.33)
        val file = ByteArrayOutputStream().also { audio.write(it, "T\u00eft", "A", "B", "jpg".toByteArray()) }.toByteArray()
        assertEquals("ftypM4A ", String(file, 4, 8))
        assertEquals(100, number(file, "stsz", 8))
        assertEquals(20, number(file, "stsz", 12))
        // Three chunks of 43, 43 and 14 frames. The first one begins right after "mdat", the second 43 frames later.
        assertEquals(3, number(file, "stco", 4))
        val sound = number(file, "stco", 8)
        assertEquals("mdat", String(file, sound - 4, 4))
        assertEquals(sound + 43 * 20 + 43 * 42 / 2, number(file, "stco", 12))
        assertEquals(sound + 2 * (50 * 20 + 50 * 49 / 2), file.size)
        assertTrue("T\u00eft" in String(file, 0, sound))
    }

    @Test fun `refuses other formats`() {
        val bad = listOf(ByteArray(0), "G@\u0011\u0010garbage".toByteArray(), piece(2).dropLast(1).toByteArray(),
            "ID3\u0004\u0000\u0000\u0000\u0000\u007f\u007f".toByteArray(Charsets.ISO_8859_1))
        for (piece in bad) assertEquals("The song has a format that cannot be saved", assertFailsWith<YouTubeException> { SavedAudio().add(piece) }.message)
    }

    // The equalizer

    private fun near(wanted: Double, value: Double, tolerance: Double) = assertTrue(abs(value - wanted) <= tolerance, "$value is not $wanted")

    /** How much a tone comes out louder, in decibels, measured on the sound itself. */
    private fun measured(bank: FilterBank, frequency: Double): Double {
        bank.reset()
        val out = DoubleArray(44100) { bank.process(0.25 * sin(2 * PI * frequency * it / 44100), 1) }
        return 10 * log10(out.drop(22050).sumOf { it * it } / 22050 / (0.25 * 0.25 / 2))
    }

    @Test fun `raises the right tones`() {
        val bank = FilterBank(listOf(6, 0, 0, 0, -6), 44100.0, 2)
        near(6.0, bank.gain(25.0), 0.6)
        near(3.0, bank.gain(60.0), 0.3)
        near(0.0, bank.gain(1000.0), 0.2)
        near(-3.0, bank.gain(14000.0), 0.3)
        near(-6.0, bank.gain(20000.0), 0.6)
        near(9.0, FilterBank(listOf(0, 0, 9, 0, 0), 44100.0, 2).gain(910.0), 0.01)
    }

    @Test fun `changes the sound as computed, never above the original`() {
        val bank = FilterBank(listOf(7, 4, -3, 2, 5), 44100.0, 2)
        for (tone in listOf(50.0, 230.0, 1000.0, 3000.0, 12000.0)) near(bank.gain(tone) + 20 * log10(bank.volume), measured(bank, tone), 0.1)
        val all = FilterBank(List(5) { 12 }, 44100.0, 2)
        for (tone in listOf(30.0, 150.0, 900.0, 5000.0, 15000.0)) assertTrue(measured(all, tone) < 0.1)
        val off = FilterBank(List(5) { 0 }, 44100.0, 2)
        assertEquals(listOf(0.1, -0.5, 0.9), listOf(0.1, -0.5, 0.9).map { off.process(it, 0) })
        assertEquals(1.0, FilterBank(listOf(0, 0, 0, 0, 12), 22050.0, 2).volume) // Cannot hold 14 kHz.
    }

    @Test fun `knows presets and quality`() {
        for ((name, gains) in Equalizer.presets) assertEquals(name, Equalizer.nameOf(gains))
        assertEquals("Custom", Equalizer.nameOf(listOf(1, 0, 0, 0, 0)))
        assertEquals("Lossless 24-bit/96 kHz", qualityText("audio/flac", 0.0, 96000, 24))
        assertEquals("Lossless 44.1 kHz", qualityText("audio/raw", 0.0, 44100, 0))
        assertEquals("AAC 128 kbps", qualityText("audio/mp4a-latm", 129478.0, 44100, 0))
        assertEquals("AAC", qualityText("audio/mp4a-latm", 0.0, 44100, 0))
        assertEquals("MP3 245 kbps", qualityText("audio/mpeg", 245300.0, 44100, 0))
        assertNull(qualityText("audio/what", 128000.0, 44100, 0))
    }
}
