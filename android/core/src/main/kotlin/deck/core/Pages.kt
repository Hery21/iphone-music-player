package deck.core

/**
 * What every screen shows and does, without a word about how it looks: each look draws these rows. The app carries out the
 * actions. The same pages as Sources/App/PLPages.m.
 */

sealed interface Screen {
    /** `filter` is a place in [SongFilters]. */
    data class Songs(val filter: Int = 0) : Screen
    /** The way to everything else, for a look without tabs. */
    data object Menu : Screen
    /** What plays next. The app makes its rows, because only the player knows. */
    data object Queue : Screen
    data object Playlists : Screen
    /** An album or artist of the phone's songs. */
    data class Group(val isAlbum: Boolean, val name: String) : Screen
    data class Kept(val kind: Library.Kept) : Screen
    data class OwnPlaylist(val id: String) : Screen
    /** A page of YouTube Music. */
    data class Web(val card: Card) : Screen
    data object Search : Screen
    data object Settings : Screen
}

sealed interface Action {
    data class Play(val songs: List<Song>, val index: Int, val shuffled: Boolean = false) : Action
    data class Open(val screen: Screen) : Action
    data class Options(val song: Song, val playlistId: String? = null, val index: Int = 0) : Action
    data class PlaylistOptions(val playlist: Playlist) : Action
    data class PlayNext(val song: Song) : Action
    data class PlayLast(val song: Song) : Action
    data class Favourite(val song: Song, val on: Boolean) : Action
    data class ChooseList(val song: Song) : Action
    data class AddTo(val playlistId: String, val song: Song) : Action
    data class NewPlaylist(val songs: List<Song>) : Action
    data class RenamePlaylist(val id: String) : Action
    data class DeletePlaylist(val id: String) : Action
    data class MoveSong(val playlistId: String, val from: Int, val to: Int) : Action
    data class RemoveSong(val playlistId: String, val index: Int) : Action
    data class Keep(val card: Card, val kept: Boolean) : Action
    data class Radio(val song: Song) : Action
    data class Search(val query: String) : Action
    data object ForgetSearches : Action
    /** Tape, Wheel or Classic. */
    data class SetLook(val look: Int) : Action
    data object OpenPlayer : Action
    data class SetLight(val light: Boolean) : Action
    data class SetKeepsPlaying(val keeps: Boolean) : Action
    /** Something that only the app knows how to do, such as jumping in the player's list. */
    data class Do(val act: () -> Unit) : Action
}

enum class RowKind { Song, List, Action, Note, Choice }

data class Row(
    val kind: RowKind,
    val title: String,
    val detail: String? = null,
    /** Short, at the right: a length or a number. */
    val value: String? = null,
    val icon: String? = null,
    /** The song, or one whose cover stands for a list. */
    val song: Song? = null,
    val imageUrl: String? = null,
    /** Chooses the colours of the row's cassette. The same thing always has the same ones. */
    val colors: UInt = 0u,
    val action: Action? = null,
    val hold: Action? = null,
    val choices: kotlin.collections.List<Pair<String, Action>> = emptyList(),
    val choice: Int = 0,
    /** Leads to another page. */
    val opens: Boolean = false,
)

/** Everything the pages are made of. */
class Shelf(val phoneSongs: kotlin.collections.List<Song>, val library: Library, val searches: kotlin.collections.List<String> = emptyList(),
    val isLight: Boolean = false, val keepsPlaying: Boolean = true,
    val look: Int = 0, val isPlaying: Boolean = false)

private fun note(text: String) = Row(RowKind.Note, text)
private fun action(title: String, icon: String, action: Action) = Row(RowKind.Action, title, icon = icon, action = action)

private fun songRow(songs: kotlin.collections.List<Song>, index: Int, hold: Action? = null): Row {
    val song = songs[index]
    return Row(RowKind.Song, song.title, song.artist, if (song.duration > 0) timeText(song.duration) else null, song = song,
        colors = numberOfName(song.album ?: song.title), action = Action.Play(songs, index), hold = hold ?: Action.Options(song))
}

fun songRows(songs: kotlin.collections.List<Song>) = songs.indices.map { songRow(songs, it) }

private fun listRow(title: String, songs: kotlin.collections.List<Song>, screen: Screen, detail: String? = null, hold: Action? = null) =
    Row(RowKind.List, title, detail ?: countText(songs.size, "song"), songs.size.toString(), song = songs.firstOrNull(),
        colors = numberOfName(title), action = Action.Open(screen), hold = hold, opens = true)

fun cardRow(card: Card, hold: Boolean = false) = Row(RowKind.List, card.title, card.subtitle, imageUrl = card.imageUrl,
    colors = numberOfName(card.title), action = Action.Open(Screen.Web(card)), hold = if (hold) Action.Keep(card, false) else null, opens = true)

/** The last one shows the albums as a row of covers. */
val SongFilters = listOf("Songs", "Albums", "Artists", "Cover Flow")

val Looks = listOf("Tape", "Wheel", "Classic")

fun titleOf(screen: Screen, shelf: Shelf): String = when (screen) {
    is Screen.Songs -> "Songs"
    Screen.Menu -> "Deck"
    Screen.Queue -> "Up next"
    Screen.Playlists -> "Playlists"
    is Screen.Group -> screen.name
    is Screen.Kept -> when (screen.kind) {
        Library.Kept.Favourites -> "Favourites"
        Library.Kept.Recent -> "Recently played"
        Library.Kept.Saved -> "Saved from YouTube"
    }
    is Screen.OwnPlaylist -> shelf.library.playlist(screen.id)?.name ?: "Playlist"
    is Screen.Web -> screen.card.title
    Screen.Search -> "Search"
    Screen.Settings -> "Settings"
}

/** The songs that the keys of an open page play and shuffle. */
fun songsOf(screen: Screen, shelf: Shelf): kotlin.collections.List<Song> = when (screen) {
    is Screen.Songs -> shelf.phoneSongs
    is Screen.Group -> (if (screen.isAlbum) albumsOf(shelf.phoneSongs) else artistsOf(shelf.phoneSongs))
        .firstOrNull { it.name == screen.name }?.songs ?: emptyList()
    is Screen.Kept -> shelf.library.songs(screen.kind)
    is Screen.OwnPlaylist -> shelf.library.playlist(screen.id)?.songs ?: emptyList()
    else -> emptyList()
}

fun rowsOf(screen: Screen, shelf: Shelf): kotlin.collections.List<Row> = when (screen) {
    is Screen.Songs -> when {
        shelf.phoneSongs.isEmpty() -> listOf(note("No songs on this phone yet. Copy some into its Music folder, or use Search."))
        screen.filter == 0 -> songRows(shelf.phoneSongs)
        screen.filter == 1 || screen.filter == 3 -> albumsOf(shelf.phoneSongs).map { listRow(it.name, it.songs, Screen.Group(true, it.name), it.detail) }
        else -> artistsOf(shelf.phoneSongs).map { listRow(it.name, it.songs, Screen.Group(false, it.name)) }
    }
    Screen.Playlists -> playlistRows(shelf)
    is Screen.OwnPlaylist -> {
        val songs = songsOf(screen, shelf)
        if (songs.isEmpty()) listOf(note("Hold a song anywhere to add it to this playlist."))
        else songs.indices.map { songRow(songs, it, Action.Options(songs[it], screen.id, it)) }
    }
    is Screen.Group, is Screen.Kept -> songsOf(screen, shelf).let { if (it.isEmpty()) listOf(note("Nothing here yet.")) else songRows(it) }
    Screen.Search -> searchStartRows(shelf)
    Screen.Settings -> settingsRows(shelf)
    Screen.Menu -> menuRows(shelf)
    // Made from YouTube's reply, see webRows, and from the player's list.
    is Screen.Web, Screen.Queue -> emptyList()
}

private fun menuRows(shelf: Shelf): kotlin.collections.List<Row> {
    fun open(title: String, icon: String, screen: Screen) = action(title, icon, Action.Open(screen)).copy(opens = true)
    val rows = mutableListOf(
        open("Playlists", "lists", Screen.Playlists), open("Cover Flow", "songs", Screen.Songs(3)), open("Songs", "songs", Screen.Songs()),
        open("Albums", "songs", Screen.Songs(1)), open("Artists", "person", Screen.Songs(2)), open("Search", "search", Screen.Search),
        open("Settings", "gear", Screen.Settings),
    )
    val songs = shelf.phoneSongs
    if (songs.isNotEmpty()) rows += action("Shuffle Songs", "shuffle", Action.Play(songs, songs.indices.random(), true))
    if (shelf.isPlaying) rows += action("Now Playing", "play", Action.OpenPlayer).copy(opens = true)
    return rows
}

private fun playlistRows(shelf: Shelf): kotlin.collections.List<Row> {
    val library = shelf.library
    val own = library.playlists.map { listRow(it.name, it.songs, Screen.OwnPlaylist(it.id), hold = Action.PlaylistOptions(it)) }
    val kept = Library.Kept.entries.filter { library.songs(it).isNotEmpty() }
        .map { listRow(titleOf(Screen.Kept(it), shelf), library.songs(it), Screen.Kept(it)) }
    return own + library.cards.map { cardRow(it, hold = true) } + kept + action("New playlist", "plus", Action.NewPlaylist(emptyList()))
}

private fun searchStartRows(shelf: Shelf): kotlin.collections.List<Row> {
    val rows = shelf.searches.map { action(it, "clock", Action.Search(it)) } + listOf(
        action("Charts", "heart", Action.Open(Screen.Web(Card(InnerTube.chartsPage, "Charts", null, null)))),
        action("New albums", "songs", Action.Open(Screen.Web(Card(InnerTube.newAlbumsPage, "New albums", null, null)))),
    )
    return if (shelf.searches.isEmpty()) rows else rows + action("Forget these searches", "trash", Action.ForgetSearches)
}

/** What was found, the phone's own songs first. */
fun searchRows(own: kotlin.collections.List<Song>, page: MusicPage?): kotlin.collections.List<Row> {
    val first = own.take(20)
    val ownRows = songRows(first).map { it.copy(detail = if (it.detail == null) "On this phone" else "${it.detail}, on this phone") }
    if (page == null) return ownRows
    return ownRows + songRows(page.songs.filter { it !in first }) + page.cards.map(::cardRow)
}

/** A page of YouTube Music: an album, artist, playlist, the charts or the new albums. */
fun webRows(card: Card, page: MusicPage, library: Library): kotlin.collections.List<Row> {
    val rows = mutableListOf<Row>()
    if (page.songs.isNotEmpty() && !card.isArtist) {
        val kept = library.hasCard(card.browseId)
        rows += action(if (kept) "In your playlists" else "Add to your playlists", if (kept) "check" else "plus", Action.Keep(card, !kept))
    }
    rows += songRows(page.songs)
    // Below an album or playlist there are others like it, which are of no use here.
    if (card.isArtist || page.songs.isEmpty()) rows += page.cards.map(::cardRow)
    return rows.ifEmpty { listOf(note("Nothing found.")) }
}

private fun settingsRows(shelf: Shelf) = listOf(
    Row(RowKind.Choice, "Player", choices = Looks.mapIndexed { index, name -> name to Action.SetLook(index) }, choice = shelf.look),
    Row(RowKind.Choice, "Colours", choices = listOf("Dark" to Action.SetLight(false), "Light" to Action.SetLight(true)), choice = if (shelf.isLight) 1 else 0),
    Row(RowKind.Choice, "After the last song", choices = listOf("More songs" to Action.SetKeepsPlaying(true), "Stop" to Action.SetKeepsPlaying(false)),
        choice = if (shelf.keepsPlaying) 0 else 1),
    note("Hold a song for more: play it next, add it to a playlist. Paste a YouTube link into Search to open it."),
    note("Wheel and Classic: turn to move, press the middle to choose and hold it for more, press Menu to go back. While a song plays, turning changes the volume, and the middle shows the lyrics."),
    note("Lyrics come from lrclib.net."),
)

/** What can be done with a song. In a playlist of one's own, also with its place there. */
fun songOptions(options: Action.Options, shelf: Shelf): kotlin.collections.List<Row> {
    val song = options.song
    val favourite = shelf.library.has(song, Library.Kept.Favourites)
    val rows = mutableListOf(
        action("Play next", "next", Action.PlayNext(song)),
        action("Play last", "queue", Action.PlayLast(song)),
        action("Add to a playlist", "plus", Action.ChooseList(song)),
        action(if (favourite) "No longer a favourite" else "Favourite", if (favourite) "heartFull" else "heart", Action.Favourite(song, !favourite)),
    )
    if (song.videoId != null) rows += action("Play similar songs", "shuffle", Action.Radio(song))
    song.albumId?.let { rows += action("Go to the album", "songs", Action.Open(Screen.Web(Card(it, song.album ?: "Album", null, null)))) }
    song.artistId?.let { rows += action("Go to the artist", "person", Action.Open(Screen.Web(Card(it, song.artist ?: "Artist", null, null)))) }
    val id = options.playlistId ?: return rows
    val size = shelf.library.playlist(id)?.songs?.size ?: 0
    if (options.index > 0) rows += action("Move up", "up", Action.MoveSong(id, options.index, options.index - 1))
    if (options.index + 1 < size) rows += action("Move down", "down", Action.MoveSong(id, options.index, options.index + 1))
    rows += action("Take it out of this playlist", "trash", Action.RemoveSong(id, options.index))
    return rows
}

fun playlistOptions(playlist: Playlist) = listOf(
    action("Rename", "pen", Action.RenamePlaylist(playlist.id)),
    action("Delete", "trash", Action.DeletePlaylist(playlist.id)),
)

fun listChoices(song: Song, library: Library) =
    library.playlists.map { action(it.name, "lists", Action.AddTo(it.id, song)) } + action("New playlist", "plus", Action.NewPlaylist(listOf(song)))
