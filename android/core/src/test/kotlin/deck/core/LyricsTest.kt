package deck.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class LyricsTest {
    private fun texts(text: String?) = lyricsFromText(text).joinToString("|") { it.text }

    @Test fun `reads timed lyrics`() {
        val lines = lyricsFromText("[ar:Ann]\r\n[00:12.50]First\r\n[01:02.00] Second \n[00:30.0]\n[00:05][00:40.00]Again\nnoise")
        assertEquals(listOf("Again" to 5.0, "First" to 12.5, "" to 30.0, "Again" to 40.0, "Second" to 62.0), lines.map { it.text to it.time })
        assertEquals(listOf(0.0, 9.5), lyricsFromText("[offset:+500]\n[00:00.20]a\n[00:10.00]b").map { it.time })
    }

    @Test fun `finds the line being sung`() {
        val lines = lyricsFromText("[00:10.00]a\n[00:20.00]b\n")
        assertEquals(listOf(null, 0, 0, 1), listOf(9.9, 10.0, 19.9, 500.0).map { lyricLineAt(lines, it) })
        assertNull(lyricLineAt(lyricsFromText("a\nb"), 5.0))
    }

    @Test fun `reads plain lyrics`() {
        assertEquals("[Chorus]|La la||La", texts("\n[Chorus]\nLa la\n\nLa\n\n"))
        assertEquals("", texts(null))
        assertEquals(0, lyricsFromText("").size)
    }

    @Test fun `asks LRCLib`() {
        assertEquals("https://lrclib.net/api/search?track_name=Rock%20%26%20Roll&artist_name=Zo%C3%AB",
            lyricsUrl("Rock & Roll (feat. Bob) [Live]", "Zo\u00eb & Ann"))
        assertEquals("https://lrclib.net/api/search?track_name=%28Intro%29", lyricsUrl("(Intro)", null))
    }

    @Test fun `chooses the best lyrics`() {
        val results = """[{"duration":200,"syncedLyrics":"live"},{"duration":180.4,"syncedLyrics":null,"plainLyrics":"plain"},
            {"duration":182,"syncedLyrics":"near"},{"duration":181,"syncedLyrics":"nearest"},5]"""
        assertEquals(listOf("nearest", "plain", null, "live"), listOf(180.0, 177.0, 100.0, 0.0).map { lyricsTextFromReply(results, it) })
        for (reply in listOf("[]", """{"code":404}""", "oops", "")) assertNull(lyricsTextFromReply(reply, 0.0))
    }
}
