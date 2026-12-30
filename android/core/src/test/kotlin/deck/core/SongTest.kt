package deck.core

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.pow
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

class SongTest {
    private fun song(title: String, artist: String? = null, album: String? = null, duration: Double = 0.0) =
        Song("phone:$title", title, artist, album, duration)

    private fun titles(songs: List<Song>) = songs.joinToString("|") { it.title }

    @Test fun `knows where it is and survives the library file`() {
        assertEquals("a:b", Song.youTube("a:b", "T").videoId)
        assertNull(song("T").videoId)
        val song = Song("youtube:1", "T", "A", "B", 12.5, -2.0, "https://i.test/1", "UC1", "MPRE1")
        val read = Song.fromJson(song.toJson())!!
        assertEquals(song, read)
        assertEquals(song.toJson(), read.toJson())
        assertNull(Song.fromJson(buildJsonObject { put("title", JsonPrimitive("T")) }))
        assertNull(Song.fromJson(JsonPrimitive("oops")))
    }

    @Test fun `sorts by title`() {
        val songs = listOf("\"Heroes\"", "99", "The Ant", "\u00c9t\u00e9", "bee", "Therapy", "\u66f2").map { song(it) }
        assertEquals("The Ant|bee|\u00c9t\u00e9|\"Heroes\"|Therapy|99|\u66f2", titles(songsByTitle(songs)))
        assertEquals(listOf("A", "E", "#", "#"), listOf("The Ant", "\u00c9t\u00e9", "99", "").map(::sectionOfName))
    }

    @Test fun `groups albums and artists`() {
        val songs = listOf(song("2", "Zed", "Mix"), song("1", "Ann", "mix"), song("3", "Ann", "Alone"), song("4"))
        val albums = albumsOf(songs)
        assertEquals(listOf("Alone" to "Ann", "Mix" to "Several artists"), albums.map { it.name to it.detail })
        assertEquals("2|1", titles(albums.last().songs))
        assertEquals("1|3", titles(artistsOf(songs).first().songs))
    }

    @Test fun `finds songs`() {
        val songs = listOf(song("Caf\u00e9", "Ann", "One"), song("Sea", "Bob"))
        assertEquals("Caf\u00e9", titles(songsMatching(songs, " ANN cafe ")))
        assertEquals("", titles(songsMatching(songs, "ann sea")))
        assertEquals("Caf\u00e9|Sea", titles(songsMatching(songs, " ")))
    }

    @Test fun `draws random songs`() {
        val songs = listOf("a", "b", "c", "d").map { song(it) }
        val orders = List(200) { randomSongs(songs, songs[1], 2) }
        assertTrue(orders.all { it.size == 2 && songs[1] !in it && it[0] != it[1] })
        assertEquals(6, orders.map(::titles).toSet().size)
        assertEquals(3, randomSongs(songs, songs[1], 25).size)
    }

    @Test fun `writes texts`() {
        assertEquals(listOf("0:05", "3:45", "1:02:03", "0:00"), listOf(5.0, 225.9, 3723.0, -1.0).map(::timeText))
        assertEquals(listOf(225.0, 3723.0, 0.0, 0.0, 0.0), listOf("3:45", "1:02:03", "1997", "2.4B plays", null).map(::secondsFromText))
        assertEquals("1 song", countText(1, "song"))
        assertEquals("0 songs", countText(0, "song"))
        assertEquals(97u * 31u + 98u, numberOfName("ab"))
        assertEquals("340 MB", sizeText(340_400_000))
        assertEquals("1.2 GB", sizeText(1_240_000_000))
    }

    @Test fun `fades fit the songs`() {
        val a = song("a", album = "One", duration = 200.0)
        val b = song("b", album = "Two", duration = 180.0)
        val brief = song("c", duration = 6.0)
        assertEquals(4.0, fadeBetween(a, 200.0, b, false, 4.0))
        assertEquals(0.0, fadeBetween(a, 200.0, b, false, 0.0))
        assertEquals(2.0, fadeBetween(a, 200.0, brief, false, 4.0))
        assertEquals(4.0, fadeBetween(a, 200.0, song("d"), false, 4.0))
        assertEquals(0.0, fadeBetween(a, 200.0, null, false, 4.0))
        // An album in its order stays whole.
        val second = song("e", album = "One", duration = 180.0)
        assertEquals(0.0, fadeBetween(a, 200.0, second, false, 4.0))
        assertEquals(4.0, fadeBetween(a, 200.0, second, true, 4.0))
        for (i in 0..8) assertEquals(1.0, fadeGain(i / 2.0, 4.0).pow(2) + fadeGain(4 - i / 2.0, 4.0).pow(2), 1e-9)
    }

    private fun turn(turns: Double, seconds: Double): Int {
        val wheel = WheelMotion()
        return (1..100).sumOf { wheel.steps(turns * 2 * PI / 100, seconds / 100) }
    }

    @Test fun moves() {
        assertTrue(turn(1.0, 3.0) in 17..18)
        assertEquals(-turn(1.0, 3.0), turn(-1.0, 3.0))
        assertTrue(turn(1.0, 0.3) in 61..219)
        assertTrue(abs(angleBetween(3.0, -3.0) - (2 * PI - 6)) < 0.001)
        assertEquals(1000.0, reelRadius(0.3, 10.0, 30.0).pow(2) + reelRadius(0.7, 10.0, 30.0).pow(2), 0.001)
        assertEquals(0.0, placeOfCover(0.0).x)
        assertTrue(placeOfCover(-1.0).angle > 1 && placeOfCover(-1.0).x == -placeOfCover(1.0).x)
        assertTrue((-16..15).all { placeOfCover(it / 4.0).x < placeOfCover((it + 1) / 4.0).x })
    }
}
