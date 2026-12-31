package deck.core

import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PagesTest {
    private val folder = createTempDirectory("deck").toFile()
    private val file = File(folder, "library.json")

    @AfterTest fun remove() {
        folder.deleteRecursively()
    }

    private fun library() = Library(file)
    private fun song(name: String, artist: String? = null, album: String? = null) = Song("youtube:$name", name, artist, album)
    private fun titles(songs: List<Song>) = songs.joinToString("") { it.title }

    @Test fun `keeps lists and forgets old recent songs`() {
        val library = library()
        for (name in listOf("a", "b", "a")) library.set(song(name), Library.Kept.Recent, true)
        library.set(song("c"), Library.Kept.Favourites, true)
        library.set(song("d"), Library.Kept.Favourites, true)
        library.set(song("c"), Library.Kept.Favourites, false)
        assertEquals("ab", titles(library().songs(Library.Kept.Recent)))
        assertEquals("d", titles(library().songs(Library.Kept.Favourites)))
        repeat(205) { library.set(song("$it"), Library.Kept.Recent, true) }
        assertEquals(200, library().songs(Library.Kept.Recent).size)
        assertEquals("204", library().songs(Library.Kept.Recent).first().title)
    }

    @Test fun `keeps playlists and cards`() {
        val library = library()
        assertNull(library.add("  "))
        val gone = library.add("Gone")!!
        val id = library.add(" Rain ", listOf(song("a")))!!.id
        library.addSongs(id, listOf(song("b"), song("a"), song("c")))
        library.delete(gone.id)
        library.rename(id, "")
        library.removeSong(id, 0)
        library.removeSong(id, 7)
        library.moveSong(id, 2, 0)
        library.moveSong(id, 2, 3)
        val card = Card("VL1", "One", null, "https://i.test/1")
        library.setCard(card, true)
        library.setCard(card, true)
        val read = library()
        assertEquals("Rain" to "cba", read.playlists.single().let { it.name to titles(it.songs) })
        assertEquals(listOf(card), read.cards)
        read.setCard(card, false)
        assertFalse(library().hasCard("VL1"))
    }

    @Test fun `sets a damaged file aside`() {
        file.writeText("""{"favourites":[{""")
        assertEquals(emptyList(), library().playlists)
        assertTrue(File(file.path + ".bad").exists())
        file.writeText("""{"favourites":[5,{}],"playlists":[{"id":"1"}],"cards":7}""")
        assertEquals(emptyList(), library().songs(Library.Kept.Favourites))
    }

    private val phone = listOf(song("A", "Ann", "One"), song("B", "Bob", "One"), song("C", "Ann"))

    private fun shelf(library: Library = library(), searches: List<String> = emptyList()) = Shelf(phone, library, searches)

    @Test fun `shows songs, albums and artists`() {
        val songs = rowsOf(Screen.Songs(), shelf())
        assertEquals(listOf("A", "B", "C"), songs.map { it.title })
        assertEquals(Action.Play(phone, 1), songs[1].action)
        val album = rowsOf(Screen.Songs(1), shelf()).single()
        assertEquals("One" to "Several artists", album.title to album.detail)
        assertEquals(Action.Open(Screen.Group(true, "One")), album.action)
        assertEquals("AC", titles(songsOf(Screen.Group(false, "Ann"), shelf())))
        assertEquals(RowKind.Note, rowsOf(Screen.Songs(), Shelf(emptyList(), library())).single().kind)
    }

    @Test fun `shows playlists, then kept lists`() {
        val library = library()
        val id = library.add("Rain", listOf(phone[0], phone[1]))!!.id
        library.set(phone[2], Library.Kept.Recent, true)
        assertEquals(listOf("Rain", "Recently played", "New playlist"), rowsOf(Screen.Playlists, shelf(library)).map { it.title })
        val rows = rowsOf(Screen.OwnPlaylist(id), shelf(library))
        assertEquals(Action.Options(phone[1], id, 1), rows[1].hold)
        val options = songOptions(Action.Options(phone[1], id, 1), shelf(library)).map { it.title }
        assertTrue("Move up" in options && "Move down" !in options && "Take it out of this playlist" in options)
    }

    @Test fun `has a menu and covers`() {
        val menu = rowsOf(Screen.Menu, shelf())
        assertEquals(listOf("Playlists", "Cover Flow", "Songs", "Albums", "Artists", "Search", "Settings", "Shuffle Songs"), menu.map { it.title })
        assertEquals("Now Playing", rowsOf(Screen.Menu, Shelf(phone, library(), isPlaying = true)).last().title)
        assertEquals(rowsOf(Screen.Songs(1), shelf()), rowsOf(Screen.Songs(3), shelf()))
        val look = rowsOf(Screen.Settings, Shelf(phone, library(), look = 2)).first()
        assertEquals("Classic" to Action.SetLook(2), look.choices[look.choice])
    }

    @Test fun `offers what a song can do`() {
        val library = library()
        val song = Song("youtube:v", "T", "Ann", "One", artistId = "UC1", albumId = "MPRE1")
        val options = songOptions(Action.Options(song), shelf(library)).map { it.title }
        assertEquals(listOf("Play next", "Play last", "Add to a playlist", "Favourite", "Save to this phone", "Play similar songs", "Go to the album", "Go to the artist"), options)
        library.set(song, Library.Kept.Favourites, true)
        assertTrue(songOptions(Action.Options(song), shelf(library)).any { it.title == "No longer a favourite" })
        assertEquals(listOf("New playlist"), listChoices(song, library).map { it.title })
    }

    @Test fun `says what is saved`() {
        val library = library()
        val saved = song("S")
        val waiting = song("W")
        library.set(saved, Library.Kept.Saved, true)
        val shelf = Shelf(phone, library, saving = Saving(listOf(waiting), song("Now"), 0.5), savedBytes = 3_000_000)
        val rows = songRows(listOf(saved, waiting, song("N"), Song("phone:1", "P")), shelf)
        assertEquals(listOf("check", "clock", "save", null), rows.map { it.button?.icon })
        assertEquals(listOf("Now", "Stop saving", "Saved from YouTube", "Remove all (3 MB)"), rowsOf(Screen.Saved, shelf).map { it.title })
        assertEquals("50%", rowsOf(Screen.Saved, shelf).first().value)
        assertEquals("2 to go", rowsOf(Screen.Settings, shelf).first { it.title == "Songs from YouTube" }.value)
        val list = Playlist("1", "Mix", listOf(saved, waiting, song("N"), phone[0]))
        assertEquals("Save 2 songs to this phone", playlistOptions(list, shelf).first().title)
        assertTrue(songOptions(Action.Options(saved), shelf).any { it.title == "Remove from this phone" })
    }

    @Test fun `has letters for long lists`() {
        val songs = songsByTitle(List(60) { song("${'a' + it % 26}$it") } + song("9"))
        val rows = songRows(songs)
        val letters = lettersOf(Screen.Songs(), rows)
        assertEquals(27, letters.size)
        assertEquals("#" to 60, letters.last())
        assertTrue(letters.all { (letter, row) -> sectionOfName(rows[row].title) == letter && (row == 0 || sectionOfName(rows[row - 1].title) != letter) })
        assertEquals(emptyList(), lettersOf(Screen.Songs(), rows.take(39)))
        assertEquals(emptyList(), lettersOf(Screen.Playlists, rows))
    }

    @Test fun `searches`() {
        assertEquals(listOf("abc", "Charts", "New albums", "Forget these searches"), rowsOf(Screen.Search, shelf(searches = listOf("abc"))).map { it.title })
        val page = MusicPage(null, null, null, listOf(phone[0], song("New")), listOf(Card("MPRE1", "Album", null, null)), null)
        val rows = searchRows(listOf(phone[0]), page)
        assertEquals(listOf("A", "New", "Album"), rows.map { it.title })
        assertEquals("Ann, on this phone", rows[0].detail)
        assertEquals(1, searchRows(listOf(phone[0]), null).size)
    }

    @Test fun `shows a page of YouTube Music`() {
        val card = Card("VL1", "List", null, null)
        val page = MusicPage(null, null, null, listOf(song("a")), listOf(Card("VL2", "Other", null, null)), null)
        assertEquals(listOf("Add to your playlists", "Save 1 song", "a"), webRows(card, page, shelf()).map { it.title })
        val artist = webRows(Card("UC1", "Ann", null, null), page, shelf())
        assertEquals(listOf("a", "Other"), artist.map { it.title })
        assertEquals("Nothing found.", webRows(card, MusicPage(null, null, null, emptyList(), emptyList(), null), shelf()).single().title)
    }
}
