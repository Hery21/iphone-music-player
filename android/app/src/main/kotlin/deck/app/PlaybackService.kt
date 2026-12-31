package deck.app

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.core.net.toUri
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.datasource.ResolvingDataSource
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.DefaultAudioSink
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.source.ShuffleOrder
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import com.google.common.util.concurrent.Futures
import deck.core.InnerTube
import deck.core.Library
import deck.core.Song
import deck.core.YouTubeException
import deck.core.fadeBetween
import deck.core.fadeGain
import deck.core.randomSongs
import deck.core.timeText
import deck.core.volumeForLoudness
import java.io.IOException
import java.util.concurrent.Executors

/** Stands for a song on YouTube until it is its turn. Only then is YouTube asked for the real address. */
private const val YouTubeHost = "youtube.deck.invalid"

fun mediaItem(song: Song): MediaItem {
    val metadata = MediaMetadata.Builder().setTitle(song.title).setArtist(song.artist).setAlbumTitle(song.album)
        .setArtworkUri(Store.coverOf(song)?.toUri()).setExtras(Bundle().apply { putString("song", song.toText()) }).build()
    val item = MediaItem.Builder().setMediaId(song.id).setMediaMetadata(metadata)
    return when {
        song.videoId == null -> item.setUri(PhoneMusic.uri(song))
        Store.library.has(song, Library.Kept.Saved) -> item.setUri(Uri.fromFile(Store.savedFile(song, "m4a")))
        else -> item.setUri("https://$YouTubeHost/${song.videoId}").setMimeType(MimeTypes.APPLICATION_M3U8)
    }.build()
}

/** The song that an item of the player's list was made from. */
fun songOf(item: MediaItem): Song = Song.fromText(item.mediaMetadata.extras?.getString("song")) ?: Song(item.mediaId, item.mediaMetadata.title?.toString() ?: "")

/** How many songs follow by themselves when the list has none left. */
private const val MoreSongs = 25

/** After this many songs in a row that cannot be played, stop instead of trying them all. */
private const val MaxFailures = 3

/** Whether the item is fetched from YouTube when it plays. */
private val MediaItem.isStream get() = localConfiguration?.uri?.host == YouTubeHost

/** Plays the music, also when the app is closed. Android's lock screen and headphones speak to its session. */
@OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService() {
    private var session: MediaSession? = null
    /**
     * The one that the session and the user know. The other one is empty, or plays the end of the song before while this one has
     * already begun the next: they change places at each fade.
     */
    private lateinit var player: ExoPlayer
    private lateinit var other: ExoPlayer
    /** How long the present fade takes, in seconds, and when it began. 0 if there is none. */
    private var fade = 0.0
    private var fadeBegan = 0L
    /** Songs in a row that did not play. */
    private var failures = 0
    /** The song after which more were looked for. */
    private var extended: String? = null
    private var lastKept = 0L
    private val background = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val sound = AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).build()

    override fun onCreate() {
        super.onCreate()
        Store.open(this)
        player = makePlayer()
        other = makePlayer()
        player.setAudioAttributes(sound, true)
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        session = MediaSession.Builder(this, player).setSessionActivity(open).setCallback(KeepAddresses).build()
        KeptQueue.read(this)?.let { (songs, position) -> player.setMediaItems(songs.map(::mediaItem), 0, position) }
        main.post(tick)
    }

    private fun makePlayer(): ExoPlayer {
        val http = DefaultHttpDataSource.Factory().setUserAgent(InnerTube.userAgent)
        // This runs on a thread of the player's, which may wait.
        val source = ResolvingDataSource.Factory(DefaultDataSource.Factory(this, http)) { spec ->
            if (spec.uri.host == YouTubeHost) spec.withUri(streamOf(spec.uri)) else spec
        }
        val renderers = object : DefaultRenderersFactory(this) {
            override fun buildAudioSink(context: Context, enableFloatOutput: Boolean, enableAudioTrackPlaybackParams: Boolean): AudioSink =
                DefaultAudioSink.Builder(context).setAudioProcessors(arrayOf<AudioProcessor>(EqualizerProcessor())).build()
        }
        val made = ExoPlayer.Builder(this, renderers)
            .setMediaSourceFactory(DefaultMediaSourceFactory(source))
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .build()
        made.addListener(Listener(made))
        return made
    }

    private fun streamOf(uri: Uri): Uri = try {
        YouTube.stream(uri.lastPathSegment!!).url.toUri()
    } catch (error: YouTubeException) {
        // The player only takes this kind of error.
        throw IOException(error.message, error)
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo) = session

    /** Swiped away while nothing plays: there is no reason to stay. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        keepQueue()
        if (!player.playWhenReady || player.mediaItemCount == 0) stopSelf()
    }

    override fun onDestroy() {
        keepQueue()
        main.removeCallbacksAndMessages(null)
        session?.release()
        session = null
        player.release()
        other.release()
        background.shutdown()
        super.onDestroy()
    }

    /** Between the app and its service, songs lose their address on the way, for safety. This puts it back. */
    private object KeepAddresses : MediaSession.Callback {
        override fun onAddMediaItems(session: MediaSession, controller: MediaSession.ControllerInfo, items: MutableList<MediaItem>) =
            Futures.immediateFuture(items.map { mediaItem(songOf(it)) }.toMutableList())
    }

    // The clock

    private val tick = object : Runnable {
        override fun run() {
            main.postDelayed(this, if (fade > 0) 40 else if (player.isPlaying) 200 else 1000)
            if (Sleep.isOver()) {
                Sleep.off()
                player.pause()
            }
            player.pauseAtEndOfMediaItems = Sleep.afterSong
            if (fade > 0) setVolumes() else if (player.isPlaying) fadeIfTime()
            val now = System.currentTimeMillis()
            if (player.isPlaying && now - lastKept > 10_000) keepQueue()
        }
    }

    /** The song that plays, then those that follow in the order they will play, so that a shuffled list stays as it was. */
    private fun following(): List<Int> {
        val timeline = player.currentTimeline
        if (timeline.isEmpty) return emptyList()
        return generateSequence(player.currentMediaItemIndex) { place ->
            timeline.getNextWindowIndex(place, Player.REPEAT_MODE_OFF, player.shuffleModeEnabled).takeIf { it != C.INDEX_UNSET }
        }.toList()
    }

    private fun keepQueue() {
        lastKept = System.currentTimeMillis()
        KeptQueue.write(this, following().take(500).map { songOf(player.getMediaItemAt(it)) }, player.currentPosition)
    }

    // Crossfade

    private fun fadeIfTime() {
        val wanted = Store.crossfade.toDouble()
        val duration = player.duration
        if (wanted <= 0 || duration == C.TIME_UNSET || player.repeatMode == Player.REPEAT_MODE_ONE || Sleep.afterSong || !player.hasNextMediaItem()) return
        val rest = (duration - player.currentPosition) / 1000.0
        // At the very end, the usual way to the next song is as good.
        if (rest > wanted || rest < 0.3) return
        val item = player.currentMediaItem ?: return
        val next = player.getMediaItemAt(player.nextMediaItemIndex)
        val length = fadeBetween(songOf(item), duration / 1000.0, songOf(next), player.shuffleModeEnabled, wanted)
        if (length <= 0 || rest > length || (next.isStream && YouTube.isRefusing)) return
        beginFade(rest)
    }

    /** The present song plays on to its end in the player it has, ever softer, while the other one begins the next. */
    private fun beginFade(length: Double) {
        val ending = player
        val beginning = other
        songDone(ending)
        val items = List(ending.mediaItemCount) { ending.getMediaItemAt(it) }
        val next = ending.nextMediaItemIndex
        beginning.shuffleModeEnabled = ending.shuffleModeEnabled
        beginning.repeatMode = ending.repeatMode
        beginning.volume = 0f
        beginning.setMediaItems(items, next, 0)
        if (ending.shuffleModeEnabled) beginning.setShuffleOrder(ShuffleOrder.DefaultShuffleOrder(orderOf(ending), System.nanoTime()))
        // Only one may listen for calls and other apps, or they would silence each other.
        ending.setAudioAttributes(sound, false)
        beginning.setAudioAttributes(sound, true)
        beginning.prepare()
        player = beginning
        other = ending
        fade = length
        fadeBegan = System.currentTimeMillis()
        session?.player = beginning
        beginning.play()
        // Or it would go on with the next song by itself.
        if (ending.currentMediaItemIndex + 1 < ending.mediaItemCount) ending.removeMediaItems(ending.currentMediaItemIndex + 1, ending.mediaItemCount)
        if (ending.currentMediaItemIndex > 0) ending.removeMediaItems(0, ending.currentMediaItemIndex)
        ending.repeatMode = Player.REPEAT_MODE_OFF
        Report.log("Fading for ${"%.1f".format(length)} s")
        afterChange()
    }

    /** All places of a shuffled list, in the order they play. */
    private fun orderOf(player: Player): IntArray {
        val timeline = player.currentTimeline
        return generateSequence(timeline.getFirstWindowIndex(true)) { place ->
            timeline.getNextWindowIndex(place, Player.REPEAT_MODE_OFF, true).takeIf { it != C.INDEX_UNSET }
        }.toList().toIntArray()
    }

    private fun setVolumes() {
        if (fade <= 0) {
            player.volume = volumeOf(player)
            return
        }
        // A stream may take a moment to begin, and then fades in from there.
        val played = if (player.playbackState == Player.STATE_READY) player.currentPosition / 1000.0 else 0.0
        val rest = fade - (System.currentTimeMillis() - fadeBegan) / 1000.0
        player.volume = volumeOf(player) * fadeGain(played, fade).toFloat()
        other.volume = volumeOf(other) * fadeGain(rest, fade).toFloat()
        if (rest <= 0 && other.mediaItemCount > 0) other.clear()
        if (rest <= 0 && played >= fade) endFade()
    }

    private fun ExoPlayer.clear() {
        stop()
        clearMediaItems()
    }

    /** The present song is heard in full, and the one before it no more. */
    private fun endFade() {
        if (fade <= 0) return
        fade = 0.0
        other.clear()
        setVolumes()
    }

    /** YouTube says how loud its songs are, so that none is much louder than the others. */
    private fun volumeOf(player: Player): Float {
        val song = player.currentMediaItem?.let(::songOf) ?: return 1f
        val loudness = song.videoId?.let(YouTube::knownStream)?.loudness ?: song.loudness
        return volumeForLoudness(loudness).toFloat()
    }

    // What happened

    private fun songDone(player: Player) {
        val song = songOf(player.currentMediaItem ?: return)
        heard(song, player.duration)
    }

    private fun heard(song: Song, duration: Long) {
        Report.log("${song.id} \"${song.title}\": played to the end${if (duration > 0) " of " + timeText(duration / 1000.0) else ""}")
        failures = 0
        Store.change { set(song, Library.Kept.Recent, true) }
    }

    /** Another song is there. */
    private fun afterChange() {
        // The same song may come again later, and then more must follow it again.
        if (player.currentMediaItem?.mediaId != extended) extended = null
        keepQueue()
        extend()
    }

    /**
     * The last song has begun: puts more behind it, so that the user sees what comes and the music goes on. After a song from
     * YouTube these are similar ones, otherwise any from this phone.
     */
    private fun extend() {
        val item = player.currentMediaItem ?: return
        if (!player.playWhenReady || !Store.keepsPlaying || Sleep.afterSong || player.repeatMode != Player.REPEAT_MODE_OFF) return
        if (player.hasNextMediaItem() || extended == item.mediaId) return
        extended = item.mediaId
        val song = songOf(item)
        val videoId = song.videoId
        background.execute {
            val found = runCatching {
                if (videoId != null) YouTube.page(InnerTube.radio(videoId)).songs.filter { it != song }.take(MoreSongs)
                else randomSongs(PhoneMusic.read(this), song, MoreSongs)
            }
            main.post {
                // The user may have chosen something else meanwhile.
                if (session == null || player.currentMediaItem?.mediaId != item.mediaId || player.hasNextMediaItem()) return@post
                Report.log("${found.getOrNull()?.size ?: 0} more songs ${found.exceptionOrNull()?.message ?: ""}")
                player.addMediaItems(found.getOrDefault(emptyList()).map(::mediaItem))
            }
        }
    }

    private inner class Listener(private val mine: ExoPlayer) : Player.Listener {
        private var previous: MediaItem? = null
        private var previousDuration = 0L

        override fun onPlaybackStateChanged(state: Int) {
            if (mine !== player || state != Player.STATE_READY) return
            failures = 0
            previousDuration = mine.duration
            setVolumes()
            extend()
        }

        override fun onMediaItemTransition(item: MediaItem?, reason: Int) {
            val done = previous
            val duration = previousDuration
            previous = item
            previousDuration = 0
            if (mine !== player) return
            if (reason == Player.MEDIA_ITEM_TRANSITION_REASON_AUTO || reason == Player.MEDIA_ITEM_TRANSITION_REASON_REPEAT) done?.let { heard(songOf(it), duration) }
            // The user went on by hand.
            if (reason == Player.MEDIA_ITEM_TRANSITION_REASON_SEEK) endFade()
            setVolumes()
            afterChange()
        }

        override fun onTimelineChanged(timeline: androidx.media3.common.Timeline, reason: Int) {
            if (mine === player && reason == Player.TIMELINE_CHANGE_REASON_PLAYLIST_CHANGED) keepQueue()
        }

        override fun onPositionDiscontinuity(before: Player.PositionInfo, after: Player.PositionInfo, reason: Int) {
            if (mine === player && reason == Player.DISCONTINUITY_REASON_SEEK) endFade()
        }

        override fun onPlayWhenReadyChanged(playWhenReady: Boolean, reason: Int) {
            if (mine !== player) return
            if (reason == Player.PLAY_WHEN_READY_CHANGE_REASON_END_OF_MEDIA_ITEM) Sleep.off()
            if (!playWhenReady) {
                endFade()
                keepQueue()
            } else {
                extend()
            }
        }

        override fun onPlayerError(error: PlaybackException) {
            if (mine !== player) return other.clear()
            val item = mine.currentMediaItem
            val refusal = generateSequence<Throwable>(error) { it.cause }.firstNotNullOfOrNull { it as? YouTubeException }
            Report.log("${item?.mediaId} \"${item?.mediaMetadata?.title}\": ${refusal?.message ?: "${error.errorCodeName}, ${error.cause}"} at ${timeText(mine.currentPosition / 1000.0)}")
            item?.mediaId?.removePrefix("youtube:")?.let(YouTube::forget)
            endFade()
            // After a robot check every song from YouTube is refused, so go on with one that is on this phone.
            val next = if (refusal?.isBotCheck == true) following().drop(1).firstOrNull { !mine.getMediaItemAt(it).isStream }
            else mine.nextMediaItemIndex.takeIf { it != C.INDEX_UNSET && ++failures < MaxFailures }
            if (next == null) return
            mine.seekTo(next, 0)
            mine.prepare()
        }
    }
}
