package deck.app

import android.Manifest
import android.content.ComponentName
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture
import com.google.common.util.concurrent.MoreExecutors
import deck.core.InnerTube
import deck.core.LinkTarget
import deck.core.SearchFilter
import deck.core.Song
import deck.core.targetOfLink
import java.util.concurrent.Executors

/** What the screens show. */
class DeckState {
    var songs by mutableStateOf<List<Song>>(emptyList())
    var mayReadSongs by mutableStateOf(true)
    var found by mutableStateOf<List<Song>>(emptyList())
    /** A line for the user in place of, or above, what was found. */
    var searchNote by mutableStateOf<String?>(null)
    var playing by mutableStateOf<Playing?>(null)
}

data class Playing(val id: String, val title: String, val artist: String?, val imageUrl: String?, val isPlaying: Boolean, val isLoading: Boolean, val problem: String?)

class MainActivity : ComponentActivity() {
    private val state = DeckState()
    private val background = Executors.newSingleThreadExecutor()
    private var connection: ListenableFuture<MediaController>? = null
    private var player: MediaController? = null
    private var searches = 0

    private val permission = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE
    private val ask = registerForActivityResult(ActivityResultContracts.RequestPermission()) { readSongs() }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(SystemBarStyle.dark(0), SystemBarStyle.dark(0))
        setContent { DeckScreen(state, ::play, ::search, { ask.launch(permission) }, ::toggle, { player?.seekToNext() }) }
        if (!maySeeSongs()) ask.launch(permission)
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
                    override fun onEvents(player: Player, events: Player.Events) = showPlayer(player)
                })
                showPlayer(controller)
            }
        }, MoreExecutors.directExecutor())
    }

    override fun onStop() {
        connection?.let(MediaController::releaseFuture)
        player = null
        super.onStop()
    }

    override fun onDestroy() {
        background.shutdown()
        super.onDestroy()
    }

    private fun showPlayer(player: Player) {
        state.playing = player.currentMediaItem?.let { item ->
            val metadata = item.mediaMetadata
            Playing(item.mediaId, metadata.title?.toString() ?: "", metadata.artist?.toString(), metadata.artworkUri?.toString(), player.isPlaying,
                player.playWhenReady && player.playbackState == Player.STATE_BUFFERING, player.playerError?.let(::describe))
        }
    }

    private fun describe(error: PlaybackException): String =
        if (state.playing?.id?.startsWith("youtube:") == true) "YouTube did not play this song. If it wants a login, that is its robot check: try later." else "This song does not play (${error.errorCodeName})"

    private fun maySeeSongs() = checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun readSongs() {
        state.mayReadSongs = maySeeSongs()
        if (!state.mayReadSongs) return
        inBackground({ PhoneMusic.read(applicationContext) }) { result -> result.onSuccess { state.songs = it } }
    }

    /** The songs around it follow. */
    private fun play(songs: List<Song>, index: Int) {
        val player = player ?: return
        player.setMediaItems(songs.map(::mediaItem), index, 0)
        player.prepare()
        player.play()
    }

    private fun toggle() {
        val player = player ?: return
        if (player.isPlaying) return player.pause()
        if (player.playbackState == Player.STATE_IDLE) player.prepare()
        player.play()
    }

    private fun search(query: String) {
        if (query.isBlank()) return
        val search = ++searches
        val target = targetOfLink(query)
        val request = when (target) {
            is LinkTarget.Video -> InnerTube.radio(target.videoId)
            is LinkTarget.Page -> InnerTube.browse(target.browseId)
            null -> InnerTube.search(query.trim(), SearchFilter.Songs)
        }
        state.found = emptyList()
        state.searchNote = "Searching\u2026"
        inBackground({ YouTube.page(request) }) { result ->
            if (search != searches) return@inBackground
            state.found = result.getOrNull()?.songs ?: emptyList()
            state.searchNote = result.exceptionOrNull()?.let { it.message ?: "It did not work." } ?: if (state.found.isEmpty()) "Nothing found." else null
        }
    }

    private fun <T> inBackground(work: () -> T, done: (Result<T>) -> Unit) {
        background.execute {
            val result = runCatching(work)
            runOnUiThread { done(result) }
        }
    }
}
