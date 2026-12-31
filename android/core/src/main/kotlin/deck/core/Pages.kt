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
    data object Equalizer : Screen
    data object Sleep : Screen
    /** The songs saved from YouTube, and how far saving is. */
    data object Saved : Screen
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
    data class Save(val songs: List<Song>) : Action
    data class RemoveSaved(val songs: List<Song>, val asks: Boolean = false) : Action
    data object StopSaving : Action
    data class SetEqualizer(val gains: List<Int>) : Action
    data class SetCrossfade(val seconds: Int) : Action
    /** 0 is off, and [SleepAfterSong] after the present song. */
    data class SetSleep(val minutes: Int) : Action
    data object SendReport : Action
    data class SetKeepsPlaying(val keeps: Boolean) : Action
    /** Something that only the app knows how to do, such as jumping in the player's list. */
    data class Do(val act: () -> Unit) : Action
}

/** For the sleep timer, in place of minutes. */
const val SleepAfterSong = -1

enum class RowKind { Song, List, Action, Note, Choice, Equalizer }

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
    /** A small button at the right, in place of [value]: an icon, what it is called, and what it does, if anything. */
    val button: Button? = null,
)

data class Button(val icon: String, val name: String, val action: Action?)

/** How far songs from YouTube are saved: which ones are waiting, and the one being saved, with its part from 0 to 1. */
class Saving(val waiting: kotlin.collections.List<Song> = emptyList(), val song: Song? = null, val progress: Double = 0.0, val problem: String? = null) {
    fun has(other: Song) = other == song || other in waiting
    val count get() = waiting.size + if (song == null) 0 else 1
}

/** Everything the pages are made of. */
class Shelf(val phoneSongs: kotlin.collections.List<Song>, val library: Library, val searches: kotlin.collections.List<String> = emptyList(),
    val isLight: Boolean = false, val keepsPlaying: Boolean = true,
    val look: Int = 0, val isPlaying: Boolean = false, val saving: Saving = Saving(), val savedBytes: Long = 0,
    val equalizer: kotlin.collections.List<Int> = Equalizer.presets.first().second, val crossfade: Int = 0,
    /** What the sleep timer says, such as "12 min". */
    val sleep: String = "Off") {
    fun isSaved(song: Song) = library.has(song, Library.Kept.Saved)
    fun canSave(song: Song) = song.videoId != null && !isSaved(song) && !saving.has(song)
}

private fun note(text: String) = Row(RowKind.Note, text)
private fun action(title: String, icon: String, action: Action) = Row(RowKind.Action, title, icon = icon, action = action)

private fun songRow(songs: kotlin.collections.List<Song>, index: Int, shelf: Shelf?, hold: Action? = null): Row {
    val song = songs[index]
    // Songs from YouTube Music say whether they are on the phone, or have a button to save them.
    val button = when {
        shelf == null || song.videoId == null -> null
        shelf.isSaved(song) -> Button("check", "On this phone", null)
        shelf.saving.has(song) -> Button("clock", "Being saved", null)
        else -> Button("save", "Save to this phone", Action.Save(listOf(song)))
    }
    return Row(RowKind.Song, song.title, song.artist, if (song.duration > 0) timeText(song.duration) else null, song = song,
        colors = numberOfName(song.album ?: song.title), action = Action.Play(songs, index), hold = hold ?: Action.Options(song), button = button)
}

/** With a shelf, songs from YouTube have a button that saves them. */
fun songRows(songs: kotlin.collections.List<Song>, shelf: Shelf? = null) = songs.indices.map { songRow(songs, it, shelf) }

/** From this many rows on, a list has letters to jump to. */
private const val LongList = 40

/** Letters, and the row where each begins. Empty for short lists and for those in another order. */
fun lettersOf(screen: Screen, rows: kotlin.collections.List<Row>): kotlin.collections.List<Pair<String, Int>> {
    if (screen !is Screen.Songs || screen.filter == 3 || rows.size < LongList) return emptyList()
    return rows.mapIndexed { index, row -> sectionOfName(row.title) to index }.distinctBy { it.first }
}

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
    Screen.Equalizer -> "Equalizer"
    Screen.Sleep -> "Sleep timer"
    Screen.Saved -> "Songs from YouTube"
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
        screen.filter == 2 && artistsOf(shelf.phoneSongs).isEmpty() -> listOf(note("Your songs name no artists."))
        screen.filter != 2 && albumsOf(shelf.phoneSongs).isEmpty() -> listOf(note("None of your songs belongs to an album."))
        screen.filter == 1 || screen.filter == 3 -> albumsOf(shelf.phoneSongs).map { listRow(it.name, it.songs, Screen.Group(true, it.name), it.detail) }
        else -> artistsOf(shelf.phoneSongs).map { listRow(it.name, it.songs, Screen.Group(false, it.name)) }
    }
    Screen.Playlists -> playlistRows(shelf)
    is Screen.OwnPlaylist -> {
        val songs = songsOf(screen, shelf)
        if (songs.isEmpty()) listOf(note("Hold a song anywhere to add it to this playlist."))
        else songs.indices.map { songRow(songs, it, shelf, Action.Options(songs[it], screen.id, it)) }
    }
    is Screen.Group, is Screen.Kept -> songsOf(screen, shelf).let { if (it.isEmpty()) listOf(note("Nothing here yet.")) else songRows(it, shelf) }
    Screen.Search -> searchStartRows(shelf)
    Screen.Settings -> settingsRows(shelf)
    Screen.Equalizer -> equalizerRows(shelf)
    Screen.Sleep -> sleepRows()
    Screen.Saved -> savedRows(shelf)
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
fun searchRows(own: kotlin.collections.List<Song>, page: MusicPage?, shelf: Shelf? = null): kotlin.collections.List<Row> {
    val first = own.take(20)
    val ownRows = songRows(first).map { it.copy(detail = if (it.detail == null) "On this phone" else "${it.detail}, on this phone") }
    if (page == null) return ownRows
    return ownRows + songRows(page.songs.filter { it !in first }, shelf) + page.cards.map(::cardRow)
}

/** A page of YouTube Music: an album, artist, playlist, the charts or the new albums. */
fun webRows(card: Card, page: MusicPage, shelf: Shelf): kotlin.collections.List<Row> {
    val rows = mutableListOf<Row>()
    if (page.songs.isNotEmpty() && !card.isArtist) {
        val kept = shelf.library.hasCard(card.browseId)
        rows += action(if (kept) "In your playlists" else "Add to your playlists", if (kept) "check" else "plus", Action.Keep(card, !kept))
        val missing = page.songs.filter(shelf::canSave)
        if (missing.isNotEmpty()) rows += action("Save ${countText(missing.size, "song")}", "save", Action.Save(missing))
    }
    rows += songRows(page.songs, shelf)
    // Below an album or playlist there are others like it, which are of no use here.
    if (card.isArtist || page.songs.isEmpty()) rows += page.cards.map(::cardRow)
    return rows.ifEmpty { listOf(note("Nothing found.")) }
}

private val Fades = listOf(0, 4, 8)

private fun equalizerRows(shelf: Shelf) = listOf(Row(RowKind.Equalizer, "Faders")) + Equalizer.presets.map { (name, gains) ->
    val isPresent = gains == shelf.equalizer
    action(name, if (isPresent) "check" else "faders", Action.SetEqualizer(gains)).copy(value = if (isPresent) "On" else null)
}

private fun sleepRows() = listOf(15, 30, 45, 60, 90).map { action("$it minutes", "clock", Action.SetSleep(it)) } +
    action("After this song", "songs", Action.SetSleep(SleepAfterSong)) + action("Off", "close", Action.SetSleep(0))

private fun savedRows(shelf: Shelf): kotlin.collections.List<Row> {
    val rows = mutableListOf<Row>()
    val saving = shelf.saving
    saving.song?.let {
        rows += Row(RowKind.Song, it.title, if (saving.waiting.isEmpty()) "Saving" else "${saving.waiting.size} more after it", "${(saving.progress * 100).toInt()}%",
            song = it, colors = numberOfName(it.album ?: it.title))
        rows += action("Stop saving", "close", Action.StopSaving)
    }
    saving.problem?.let { rows += note("Not saved. $it") }
    val saved = shelf.library.songs(Library.Kept.Saved)
    if (saved.isNotEmpty()) {
        rows += listRow("Saved from YouTube", saved, Screen.Kept(Library.Kept.Saved))
        rows += action("Remove all (${sizeText(shelf.savedBytes)})", "trash", Action.RemoveSaved(saved, asks = true))
    }
    return rows.ifEmpty { listOf(note("Songs you save from YouTube Music play without the internet. Find some in Search.")) }
}

private fun settingsRows(shelf: Shelf) = listOf(
    Row(RowKind.Choice, "Player", choices = Looks.mapIndexed { index, name -> name to Action.SetLook(index) }, choice = shelf.look),
    Row(RowKind.Choice, "Colours", choices = listOf("Dark" to Action.SetLight(false), "Light" to Action.SetLight(true)), choice = if (shelf.isLight) 1 else 0),
    Row(RowKind.Choice, "After the last song", choices = listOf("More songs" to Action.SetKeepsPlaying(true), "Stop" to Action.SetKeepsPlaying(false)),
        choice = if (shelf.keepsPlaying) 0 else 1),
    Row(RowKind.Choice, "Crossfade", choices = Fades.map { (if (it == 0) "Off" else "$it seconds") to Action.SetCrossfade(it) },
        choice = maxOf(0, Fades.indexOf(shelf.crossfade))),
    action("Equalizer", "faders", Action.Open(Screen.Equalizer)).copy(value = Equalizer.nameOf(shelf.equalizer)),
    action("Sleep timer", "clock", Action.Open(Screen.Sleep)).copy(value = shelf.sleep),
    action("Songs from YouTube", "save", Action.Open(Screen.Saved)).copy(value = if (shelf.saving.count > 0) "${shelf.saving.count} to go" else sizeText(shelf.savedBytes)),
    action("Send the report", "share", Action.SendReport),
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
    if (song.videoId != null) {
        if (shelf.isSaved(song)) rows += action("Remove from this phone", "trash", Action.RemoveSaved(listOf(song)))
        if (shelf.canSave(song)) rows += action("Save to this phone", "save", Action.Save(listOf(song)))
        rows += action("Play similar songs", "shuffle", Action.Radio(song))
    }
    song.albumId?.let { rows += action("Go to the album", "songs", Action.Open(Screen.Web(Card(it, song.album ?: "Album", null, null)))) }
    song.artistId?.let { rows += action("Go to the artist", "person", Action.Open(Screen.Web(Card(it, song.artist ?: "Artist", null, null)))) }
    val id = options.playlistId ?: return rows
    val size = shelf.library.playlist(id)?.songs?.size ?: 0
    if (options.index > 0) rows += action("Move up", "up", Action.MoveSong(id, options.index, options.index - 1))
    if (options.index + 1 < size) rows += action("Move down", "down", Action.MoveSong(id, options.index, options.index + 1))
    rows += action("Take it out of this playlist", "trash", Action.RemoveSong(id, options.index))
    return rows
}

fun playlistOptions(playlist: Playlist, shelf: Shelf) = listOfNotNull(
    playlist.songs.filter(shelf::canSave).ifEmpty { null }?.let { action("Save ${countText(it.size, "song")} to this phone", "save", Action.Save(it)) },
    action("Rename", "pen", Action.RenamePlaylist(playlist.id)),
    action("Delete", "trash", Action.DeletePlaylist(playlist.id)),
)

fun listChoices(song: Song, library: Library) =
    library.playlists.map { action(it.name, "lists", Action.AddTo(it.id, song)) } + action("New playlist", "plus", Action.NewPlaylist(listOf(song)))
