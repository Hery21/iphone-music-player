package deck.app

import android.Manifest
import android.content.ComponentName
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.media3.common.C
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture
import com.google.common.util.concurrent.MoreExecutors
import deck.core.Action
import deck.core.Card
import deck.core.InnerTube
import deck.core.LinkTarget
import deck.core.LyricLine
import deck.core.MusicPage
import deck.core.Row
import deck.core.RowKind
import deck.core.Screen
import deck.core.SearchFilter
import deck.core.SleepAfterSong
import deck.core.Song
import deck.core.listChoices
import deck.core.lyricsFromText
import deck.core.lyricsTextFromReply
import deck.core.lyricsUrl
import deck.core.playlistOptions
import deck.core.qualityText
import deck.core.searchRows
import deck.core.songOptions
import deck.core.songRows
import deck.core.songsMatching
import deck.core.targetOfLink
import deck.core.webRows
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

data class Playing(
    val id: String, val title: String, val artist: String?, val album: String?, val imageUrl: String?, val isPlaying: Boolean, val isLoading: Boolean,
    val problem: String?, val position: Long, val duration: Long, val isShuffled: Boolean, val repeat: Int, val quality: String?,
)

/** The place of the menu's pages, after those of the tabs. */
const val MenuTab = 4

/** What the screens show. It outlives a turned phone, as the activity is not made anew then. */
class DeckState {
    private var stacks by mutableStateOf(listOf(Screen.Songs(), Screen.Playlists, Screen.Search, Screen.Settings, Screen.Menu).map { listOf<Screen>(it) })
    var tab by mutableIntStateOf(0)
        private set
    val screen get() = stacks[tab].last()
    val depth get() = stacks[tab].size

    var query by mutableStateOf("")
    var searchFilter by mutableIntStateOf(0)
    /** The rows of a page of YouTube Music or of what was found, and a line above them. */
    var web by mutableStateOf<List<Row>>(emptyList())
    var note by mutableStateOf<String?>(null)

    var playing by mutableStateOf<Playing?>(null)
    var upNext by mutableStateOf<List<Row>>(emptyList())
    var showsPlayer by mutableStateOf(false)
    var showsLyrics by mutableStateOf(false)
    var lyrics by mutableStateOf<List<LyricLine>>(emptyList())
    var lyricsNote by mutableStateOf<String?>(null)
    var sheets by mutableStateOf<List<SheetPage>>(emptyList())
    var question by mutableStateOf<Ask?>(null)
    var message by mutableStateOf<String?>(null)

    var onScreen: (Screen) -> Unit = {}

    val canGoBack get() = sheets.isNotEmpty() || showsPlayer || depth > 1 || (tab != 0 && tab != MenuTab)

    /** For the wheel: which row of each open page is chosen. */
    private val chosen = mutableStateMapOf<String, Int>()
    private val place get() = sheets.lastOrNull()?.let { "sheet ${System.identityHashCode(it)}" } ?: "$tab $depth"
    var selected: Int
        get() = chosen[place] ?: 0
        set(value) {
            chosen[place] = value
        }

    /** Classic has a menu in place of tabs. The settings stay open, as that is where the look is changed. */
    fun lookChanged(isClassic: Boolean) {
        if (isClassic == (tab == MenuTab)) return
        if (isClassic) show(MenuTab, listOf(Screen.Menu, Screen.Settings)) else show(3, listOf(Screen.Settings))
    }

    fun startAtMenu() = show(MenuTab, listOf(Screen.Menu))

    private fun show(tab: Int, stack: List<Screen>) {
        this.tab = tab
        stacks = stacks.toMutableList().also { it[tab] = stack }
        web = emptyList()
        note = null
        onScreen(screen)
    }

    fun selectTab(index: Int) = show(index, if (index == tab) stacks[index].take(1) else stacks[index])
    fun open(screen: Screen) {
        chosen.remove("$tab ${depth + 1}")
        show(tab, stacks[tab] + screen)
    }

    fun replace(screen: Screen) {
        chosen.remove("$tab $depth")
        show(tab, stacks[tab].dropLast(1) + screen)
    }

    fun back() {
        when {
            sheets.isNotEmpty() -> sheets = sheets.dropLast(1)
            showsLyrics -> showsLyrics = false
            showsPlayer -> showsPlayer = false
            depth > 1 -> show(tab, stacks[tab].dropLast(1))
            else -> selectTab(0)
        }
    }
}

/** Everything the user can ask for. */
interface Controls {
    fun act(action: Action)
    fun toggle()
    fun next()
    fun previous()
    fun seek(position: Long)
    fun shuffle()
    fun repeat()
    /** The song in the player. */
    fun song(): Song?
    fun type(query: String)
    fun filterSearch(filter: Int)
    fun volume(steps: Int)
}

class MainActivity : ComponentActivity(), Controls {
    private val state = DeckState()
    private val background = Executors.newFixedThreadPool(2)
    private val main = Handler(Looper.getMainLooper())
    private var connection: ListenableFuture<MediaController>? = null
    private var player: MediaController? = null
    private var requests = 0
    private var lyricsSong: String? = null

    private val permission = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE
    private val ask = registerForActivityResult(ActivityResultContracts.RequestPermission()) { readSongs() }

    private val askToNotify = registerForActivityResult(ActivityResultContracts.RequestPermission()) {}
    private var askedToNotify = false

    private var shownSaving: Pair<Int, Int>? = null

    /** Twice a second while the app is seen. */
    private val tick = object : Runnable {
        override fun run() {
            player?.let(::showPlayer)
            // The rows that say what is saved are made here, because a page of YouTube Music is not made anew by itself.
            val shown = Store.changes to Saver.saving.count
            if (shown != shownSaving) {
                shownSaving = shown
                savingChanged()
            }
            main.postDelayed(this, 500)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Store.open(this)
        showBars()
        state.onScreen = ::load
        if (Store.look == Look.Classic) state.startAtMenu()
        setContent { DeckScreen(state, this) }
        if (!maySeeSongs()) ask.launch(permission)
    }

    /** Android's own bars. Classic shows the time, signal and battery on the player, so the one at the top goes. Pulled down, it comes back for a moment. */
    private fun showBars() {
        val style = if (Store.isLight) SystemBarStyle.light(0, 0) else SystemBarStyle.dark(0)
        enableEdgeToEdge(style, style)
        // The look also goes behind the camera, or a black strip would stay where the bar was.
        window.attributes = window.attributes.apply { layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS }
        val bars = WindowCompat.getInsetsController(window, window.decorView)
        bars.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        if (Store.look == Look.Classic) bars.hide(WindowInsetsCompat.Type.statusBars()) else bars.show(WindowInsetsCompat.Type.statusBars())
    }

    override fun onStart() {
        super.onStart()
        readSongs()
        val future = MediaController.Builder(this, SessionToken(this, ComponentName(this, PlaybackService::class.java))).buildAsync()
        connection = future
        future.addListener({
            if (future.isCancelled) return@addListener
            player = future.get().also { controller ->
                controller.addListener(object : Player.Listener {
                    override fun onEvents(player: Player, events: Player.Events) {
                        showPlayer(player)
                        showUpNext(player)
                    }
                })
                showPlayer(controller)
                showUpNext(controller)
            }
        }, MoreExecutors.directExecutor())
        main.post(tick)
    }

    override fun onStop() {
        main.removeCallbacks(tick)
        connection?.let(MediaController::releaseFuture)
        player = null
        super.onStop()
    }

    override fun onDestroy() {
        background.shutdown()
        super.onDestroy()
    }

    private fun maySeeSongs() = checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun readSongs() {
        if (!maySeeSongs()) return
        inBackground({ PhoneMusic.read(applicationContext) }) { result -> result.onSuccess { Store.phoneSongs = it } }
    }

    private fun <T> inBackground(work: () -> T, done: (Result<T>) -> Unit) {
        background.execute {
            val result = runCatching(work)
            runOnUiThread { done(result) }
        }
    }

    private fun say(text: String) {
        state.message = text
        main.postDelayed({ if (state.message == text) state.message = null }, 2500)
    }

    // The player

    private fun showPlayer(player: Player) {
        val item = player.currentMediaItem
        Store.isPlaying = item != null
        if (item == null) {
            state.playing = null
            state.showsPlayer = false
            state.showsLyrics = false
            return
        }
        val song = songOf(item)
        val format = player.currentTracks.groups.firstOrNull { it.type == C.TRACK_TYPE_AUDIO && it.isSelected }?.getTrackFormat(0)
        // The parts of a stream do not say how they are encoded, but YouTube did.
        val rate = format?.averageBitrate?.takeIf { it > 0 }?.toDouble() ?: song.videoId?.let(YouTube::knownStream)?.bitsPerSecond ?: format?.bitrate?.toDouble() ?: 0.0
        val bits = when (format?.pcmEncoding) {
            C.ENCODING_PCM_16BIT -> 16
            C.ENCODING_PCM_24BIT -> 24
            C.ENCODING_PCM_32BIT -> 32
            else -> 0
        }
        val quality = format?.let { qualityText(it.sampleMimeType, rate, it.sampleRate, bits) }
        state.playing = Playing(item.mediaId, song.title, song.artist, song.album, Store.coverOf(song), player.isPlaying,
            player.playWhenReady && player.playbackState == Player.STATE_BUFFERING, player.playerError?.let(::describe),
            player.currentPosition.coerceAtLeast(0), player.duration.takeIf { it != C.TIME_UNSET } ?: 0, player.shuffleModeEnabled, player.repeatMode, quality)
        if (state.showsLyrics) loadLyrics(song, state.playing!!.duration)
    }

    private fun describe(error: PlaybackException) =
        if (player?.currentMediaItem?.mediaId?.startsWith("youtube:") == true) "YouTube did not play this song. If it wants a login, that is its robot check: try later."
        else "This song does not play (${error.errorCodeName})"

    /** Where in the player's list the songs that follow are, in the order they will play. */
    private fun upcoming(player: Player): List<Int> {
        val timeline = player.currentTimeline
        if (timeline.isEmpty) return emptyList()
        return generateSequence(player.currentMediaItemIndex) {
            timeline.getNextWindowIndex(it, Player.REPEAT_MODE_OFF, player.shuffleModeEnabled).takeIf { next -> next != C.INDEX_UNSET }
        }.drop(1).take(200).toList()
    }

    private fun showUpNext(player: Player) {
        val places = upcoming(player)
        val songs = places.map { songOf(player.getMediaItemAt(it)) }
        state.upNext = if (songs.isEmpty()) listOf(Row(RowKind.Note, "Nothing comes after this song."))
        else songRows(songs).mapIndexed { i, row ->
            row.copy(action = Action.Do { this.player?.seekTo(places[i], 0) }, hold = Action.Do { showUpcoming(places[i], songs[i]) })
        }
    }

    /** What can be done with one of the songs that follow. */
    private fun showUpcoming(place: Int, song: Song) {
        val player = player ?: return
        fun choice(title: String, icon: String, act: () -> Unit) = Row(RowKind.Action, title, icon = icon, action = Action.Do(act))
        val rows = mutableListOf(choice("Take it out", "trash") { player.removeMediaItem(place) })
        // A shuffled list has an order of its own, which cannot be changed by hand.
        if (!player.shuffleModeEnabled) {
            val following = player.currentMediaItemIndex + 1
            if (place > following) rows += choice("Play it next", "up") { player.moveMediaItem(place, following) }
            if (place + 1 < player.mediaItemCount) rows += choice("Move down", "down") { player.moveMediaItem(place, place + 1) }
        }
        state.sheets = listOf(SheetPage(song.title, rows + songOptions(Action.Options(song), Store.shelf())))
    }

    override fun toggle() {
        val player = player ?: return
        if (player.isPlaying) return player.pause()
        if (player.playbackState == Player.STATE_IDLE) player.prepare()
        player.play()
    }

    override fun next() {
        player?.seekToNext()
    }

    override fun previous() {
        player?.seekToPrevious()
    }

    override fun seek(position: Long) {
        player?.seekTo(position)
    }

    override fun shuffle() {
        player?.let { it.shuffleModeEnabled = !it.shuffleModeEnabled }
    }

    override fun repeat() {
        // Off, all, one.
        player?.let {
            it.repeatMode = when (it.repeatMode) {
                Player.REPEAT_MODE_OFF -> Player.REPEAT_MODE_ALL
                Player.REPEAT_MODE_ALL -> Player.REPEAT_MODE_ONE
                else -> Player.REPEAT_MODE_OFF
            }
        }
    }

    override fun volume(steps: Int) {
        val audio = getSystemService(AudioManager::class.java)
        val most = audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        // The wheel is finer than the phone's volume, so small turns are kept until they are enough for a step.
        volumeRest += steps * most * 0.03f
        val change = volumeRest.toInt()
        volumeRest -= change
        val volume = (audio.getStreamVolume(AudioManager.STREAM_MUSIC) + change).coerceIn(0, most)
        if (change != 0) audio.setStreamVolume(AudioManager.STREAM_MUSIC, volume, 0)
        say("Volume ${volume * 100 / most}%")
    }

    private var volumeRest = 0f

    override fun song() = player?.currentMediaItem?.let(::songOf)

    private fun play(songs: List<Song>, index: Int, shuffled: Boolean) {
        val player = player ?: return
        player.shuffleModeEnabled = shuffled || player.shuffleModeEnabled
        player.setMediaItems(songs.map(::mediaItem), index, 0)
        player.prepare()
        player.play()
        state.showsPlayer = true
    }

    // The pages

    override fun act(action: Action) {
        val sheet = state.sheets.lastOrNull()
        // Choosing something on a sheet closes it, unless it leads further.
        val staysOnSheet = action is Action.ChooseList || action is Action.NewPlaylist
        if (sheet != null && !staysOnSheet) state.sheets = emptyList()
        when (action) {
            is Action.Play -> play(action.songs, action.index, action.shuffled)
            is Action.Open -> {
                state.showsPlayer = false
                state.open(action.screen)
            }
            is Action.Options -> state.sheets = listOf(SheetPage(action.song.title, songOptions(action, Store.shelf())))
            is Action.PlaylistOptions -> state.sheets = listOf(SheetPage(action.playlist.name, playlistOptions(action.playlist, Store.shelf())))
            is Action.PlayNext -> player?.let {
                if (it.mediaItemCount == 0) play(listOf(action.song), 0, false) else it.addMediaItem(it.currentMediaItemIndex + 1, mediaItem(action.song))
                say("Plays next.")
            }
            is Action.PlayLast -> player?.let {
                if (it.mediaItemCount == 0) play(listOf(action.song), 0, false) else it.addMediaItem(mediaItem(action.song))
                say("Added to the end.")
            }
            is Action.Favourite -> Store.change { set(action.song, deck.core.Library.Kept.Favourites, action.on) }
            is Action.ChooseList -> state.sheets = listOf(SheetPage("Add to a playlist", listChoices(action.song, Store.library)))
            is Action.AddTo -> {
                Store.change { addSongs(action.playlistId, listOf(action.song)) }
                say("Added to ${Store.library.playlist(action.playlistId)?.name}.")
            }
            is Action.NewPlaylist -> state.question = Ask("New playlist", "", "OK") { name ->
                state.sheets = emptyList()
                Store.change { add(name, action.songs) }
            }
            is Action.RenamePlaylist -> state.question = Ask("Rename the playlist", Store.library.playlist(action.id)?.name ?: "", "OK") { name ->
                Store.change { rename(action.id, name) }
            }
            is Action.DeletePlaylist -> state.question = Ask("Delete the playlist \"${Store.library.playlist(action.id)?.name}\"? Its songs stay.", null, "Delete") {
                Store.change { delete(action.id) }
            }
            is Action.MoveSong -> Store.change { moveSong(action.playlistId, action.from, action.to) }
            is Action.RemoveSong -> Store.change { removeSong(action.playlistId, action.index) }
            is Action.Keep -> {
                Store.change { setCard(action.card, action.kept) }
                (state.screen as? Screen.Web)?.let { showWeb(it.card) }
            }
            is Action.Radio -> inBackground({ YouTube.page(InnerTube.radio(action.song.videoId!!)).songs }) { result ->
                val songs = result.getOrNull()
                if (songs.isNullOrEmpty()) say(result.exceptionOrNull()?.message ?: "YouTube has no similar songs.") else play(songs, 0, false)
            }
            is Action.Search -> search(action.query)
            Action.ForgetSearches -> Store.searches = emptyList()
            is Action.SetLight -> {
                Store.isLight = action.light
                showBars()
            }
            is Action.SetLook -> {
                Store.look = action.look
                showBars()
                state.lookChanged(action.look == Look.Classic)
            }
            Action.OpenPlayer -> state.showsPlayer = true
            is Action.Save -> {
                if (Build.VERSION.SDK_INT >= 33 && !askedToNotify) {
                    askedToNotify = true
                    askToNotify.launch(Manifest.permission.POST_NOTIFICATIONS)
                }
                Saver.save(this, action.songs)
                say(if (action.songs.size == 1) "Saving." else "Saving. See Settings for how far it is.")
            }
            Action.StopSaving -> Saver.stop()
            is Action.RemoveSaved -> if (action.asks) {
                state.question = Ask("Remove all songs from YouTube from this phone?", null, "Remove") { Store.removeSaved(action.songs) }
            } else {
                Store.removeSaved(action.songs)
            }
            is Action.SetEqualizer -> Store.equalizer = action.gains
            is Action.SetCrossfade -> Store.crossfade = action.seconds
            is Action.SetSleep -> {
                when (action.minutes) {
                    0 -> Sleep.off()
                    SleepAfterSong -> Sleep.afterThisSong()
                    else -> Sleep.after(action.minutes)
                }
                state.back()
            }
            Action.SendReport -> Report.share(this)
            is Action.SetKeepsPlaying -> Store.keepsPlaying = action.keeps
            is Action.Do -> action.act()
        }
    }

    /** Fills a page of YouTube Music, or what was found, when it comes into sight. */
    private fun load(screen: Screen) {
        requests++
        if (screen is Screen.Web) loadWeb(screen.card)
        if (screen is Screen.Search && state.query.isNotEmpty()) search(state.query)
    }

    private var page: MusicPage? = null

    private fun showWeb(card: Card) {
        page?.let { state.web = webRows(card, it, Store.shelf()) }
    }

    private fun loadWeb(card: Card) {
        val request = ++requests
        page = null
        state.note = "Loading\u2026"
        inBackground({ everything(InnerTube.browse(card.browseId)) }) { result ->
            if (request != requests) return@inBackground
            page = result.getOrNull()
            state.note = result.exceptionOrNull()?.let { it.message ?: "It did not work." }
            showWeb(card)
        }
    }

    /** A page with what follows it, up to a length that a phone can still show at once. */
    private fun everything(first: deck.core.Request): MusicPage {
        var page = YouTube.page(first)
        var parts = 1
        while (parts++ < 5) {
            val more = page.continuation ?: break
            val next = runCatching { YouTube.page(InnerTube.more(first, more)) }.getOrNull() ?: break
            if (next.songs.isEmpty() && next.cards.isEmpty()) break
            page = MusicPage(page.title, page.subtitle, page.imageUrl, (page.songs + next.songs).distinct(), (page.cards + next.cards).distinctBy { it.browseId }, next.continuation)
        }
        return page
    }

    /** The phone's songs show while typing. YouTube is asked when the user is done. */
    override fun type(query: String) {
        state.query = query
        lastSearch = null
        requests++
        state.note = null
        state.web = if (query.isBlank() || state.searchFilter != 0) emptyList() else searchRows(songsMatching(Store.phoneSongs, query), null)
    }

    override fun filterSearch(filter: Int) {
        state.searchFilter = filter
        if (state.query.isNotBlank()) search(state.query)
    }

    private fun search(text: String) {
        val query = text.trim()
        if (query.isEmpty()) return
        state.query = query
        val request = ++requests
        val target = targetOfLink(query)
        if (target is LinkTarget.Page) return state.open(Screen.Web(Card(target.browseId, "YouTube Music", null, null)))
        if (target == null) Store.searches = listOf(query) + (Store.searches - query)
        val own = if (state.searchFilter == 0 && target == null) songsMatching(Store.phoneSongs, query) else emptyList()
        state.web = searchRows(own, null)
        state.note = "Asking YouTube Music\u2026"
        lastSearch = null
        val youTube = if (target is LinkTarget.Video) InnerTube.radio(target.videoId) else InnerTube.search(query, SearchFilter.entries[state.searchFilter])
        inBackground({ YouTube.page(youTube) }) { result ->
            if (request != requests) return@inBackground
            lastSearch = own to result.getOrNull()
            showFound()
            state.note = result.exceptionOrNull()?.let { it.message ?: "It did not work." } ?: if (state.web.isEmpty()) "Nothing found." else null
        }
    }

    /** What was found last, for making its rows again when a song of it has been saved. */
    private var lastSearch: Pair<List<Song>, MusicPage?>? = null

    private fun showFound() {
        lastSearch?.let { (own, page) -> state.web = searchRows(own, page, Store.shelf()) }
    }

    /** Songs in sight say whether they are saved. */
    private fun savingChanged() {
        val screen = state.screen
        if (screen is Screen.Web) showWeb(screen.card)
        if (screen is Screen.Search && state.query.isNotEmpty()) showFound()
    }

    // Lyrics

    private fun loadLyrics(song: Song, duration: Long) {
        if (lyricsSong == song.id || duration <= 0) return
        lyricsSong = song.id
        state.lyrics = emptyList()
        state.lyricsNote = "Looking for the lyrics\u2026"
        inBackground({
            val kept = File(cacheDir, "lyrics-" + song.id.replace(Regex("[^A-Za-z0-9_-]"), "_"))
            if (kept.exists()) return@inBackground kept.readText()
            val connection = URL(lyricsUrl(song.title, song.artist)).openConnection() as HttpURLConnection
            connection.connectTimeout = 20_000
            connection.readTimeout = 20_000
            connection.setRequestProperty("User-Agent", "Deck")
            try {
                lyricsTextFromReply(connection.inputStream.use { it.readBytes().decodeToString() }, duration / 1000.0)?.also(kept::writeText)
            } finally {
                connection.disconnect()
            }
        }) { result ->
            if (lyricsSong != song.id) return@inBackground
            state.lyrics = lyricsFromText(result.getOrNull())
            state.lyricsNote = if (result.isFailure) "The lyrics could not be fetched." else if (state.lyrics.isEmpty()) "No lyrics were found for this song." else null
            if (result.isFailure) lyricsSong = null
        }
    }
}
