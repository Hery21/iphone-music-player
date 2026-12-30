package deck.app

import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.util.Log
import androidx.annotation.OptIn
import androidx.core.net.toUri
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.datasource.ResolvingDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import deck.core.InnerTube
import deck.core.Song
import deck.core.YouTubeException
import deck.core.volumeForLoudness
import java.io.IOException

/** Stands for a song on YouTube until it is its turn. Only then is YouTube asked for the real address. */
private const val YouTubeHost = "youtube.deck.invalid"

fun mediaItem(song: Song): MediaItem {
    val metadata = MediaMetadata.Builder().setTitle(song.title).setArtist(song.artist).setAlbumTitle(song.album)
        .setArtworkUri(song.imageUrl?.toUri()).build()
    val videoId = song.videoId
    val item = MediaItem.Builder().setMediaId(song.id).setMediaMetadata(metadata)
    if (videoId == null) item.setUri(PhoneMusic.uri(song)) else item.setUri("https://$YouTubeHost/$videoId").setMimeType(MimeTypes.APPLICATION_M3U8)
    return item.build()
}

private fun videoId(item: MediaItem?) = item?.mediaId?.takeIf { it.startsWith("youtube:") }?.removePrefix("youtube:")

/** Plays the music, also when the app is closed. Android's lock screen and headphones speak to its session. */
@OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService() {
    private var session: MediaSession? = null
    /** Songs in a row that did not play. */
    private var failures = 0

    override fun onCreate() {
        super.onCreate()
        val http = DefaultHttpDataSource.Factory().setUserAgent(InnerTube.userAgent)
        // This runs on a thread of the player's, which may wait.
        val source = ResolvingDataSource.Factory(DefaultDataSource.Factory(this, http)) { spec ->
            if (spec.uri.host == YouTubeHost) spec.withUri(streamOf(spec.uri)) else spec
        }
        val player = ExoPlayer.Builder(this)
            .setMediaSourceFactory(DefaultMediaSourceFactory(source))
            .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).build(), true)
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .build()
        player.addListener(Listener(player))
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        session = MediaSession.Builder(this, player).setSessionActivity(open).setCallback(KeepAddresses).build()
    }

    private fun streamOf(uri: Uri): Uri = try {
        YouTube.stream(uri.lastPathSegment!!).url.toUri()
    } catch (error: YouTubeException) {
        // The player only takes this kind of error.
        throw IOException(error.message, error)
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo) = session

    override fun onDestroy() {
        session?.run {
            player.release()
            release()
        }
        session = null
        super.onDestroy()
    }

    /** Between the app and its service, songs lose their address on the way, for safety. This puts it back. */
    private object KeepAddresses : MediaSession.Callback {
        override fun onAddMediaItems(session: MediaSession, controller: MediaSession.ControllerInfo, items: MutableList<MediaItem>) =
            com.google.common.util.concurrent.Futures.immediateFuture(items.map { item ->
                val metadata = item.mediaMetadata
                val song = Song(item.mediaId, metadata.title?.toString() ?: "", metadata.artist?.toString(), metadata.albumTitle?.toString(),
                    imageUrl = metadata.artworkUri?.toString())
                mediaItem(song)
            }.toMutableList())
    }

    private inner class Listener(private val player: Player) : Player.Listener {
        override fun onPlaybackStateChanged(state: Int) {
            if (state != Player.STATE_READY) return
            failures = 0
            // YouTube says how loud its songs are, so that none is much louder than the others.
            val stream = videoId(player.currentMediaItem)?.let(YouTube::knownStream)
            player.volume = volumeForLoudness(stream?.loudness ?: 0.0).toFloat()
        }

        override fun onMediaItemTransition(item: MediaItem?, reason: Int) {
            Log.i("Deck", "Now ${item?.mediaId}, reason $reason")
        }

        override fun onPlayerError(error: PlaybackException) {
            val refusal = generateSequence<Throwable>(error) { it.cause }.firstNotNullOfOrNull { it as? YouTubeException }
            Log.w("Deck", "${player.currentMediaItem?.mediaId}: ${refusal?.message ?: error.errorCodeName}")
            videoId(player.currentMediaItem)?.let(YouTube::forget)
            // After a robot check every song from YouTube is refused, so go on with one that is on this phone.
            val next = if (refusal?.isBotCheck == true) {
                (player.currentMediaItemIndex + 1 until player.mediaItemCount).firstOrNull { videoId(player.getMediaItemAt(it)) == null }
            } else {
                player.nextMediaItemIndex.takeIf { it != C.INDEX_UNSET && ++failures < 3 }
            } ?: return
            player.seekTo(next, 0)
            player.prepare()
        }
    }
}
