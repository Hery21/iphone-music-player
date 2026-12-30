package deck.app

import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.os.Bundle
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
import deck.core.Library
import deck.core.randomSongs
import deck.core.Song
import deck.core.YouTubeException
import deck.core.volumeForLoudness
import java.io.IOException
import java.util.concurrent.Executors

/** Stands for a song on YouTube until it is its turn. Only then is YouTube asked for the real address. */
private const val YouTubeHost = "youtube.deck.invalid"

fun mediaItem(song: Song): MediaItem {
    val metadata = MediaMetadata.Builder().setTitle(song.title).setArtist(song.artist).setAlbumTitle(song.album)
        .setArtworkUri(song.imageUrl?.toUri())
        .setExtras(Bundle().apply {
            putString("artist", song.artistId)
            putString("album", song.albumId)
        }).build()
    val videoId = song.videoId
    val item = MediaItem.Builder().setMediaId(song.id).setMediaMetadata(metadata)
    if (videoId == null) item.setUri(PhoneMusic.uri(song)) else item.setUri("https://$YouTubeHost/$videoId").setMimeType(MimeTypes.APPLICATION_M3U8)
    return item.build()
}

/** What a song in the player's list says of itself. */
fun songOf(item: MediaItem): Song {
    val metadata = item.mediaMetadata
    return Song(item.mediaId, metadata.title?.toString() ?: "", metadata.artist?.toString(), metadata.albumTitle?.toString(),
        imageUrl = metadata.artworkUri?.toString(), artistId = metadata.extras?.getString("artist"), albumId = metadata.extras?.getString("album"))
}

/** How many songs follow by themselves when the list has none left. */
private const val MoreSongs = 25

private fun videoId(item: MediaItem?) = item?.mediaId?.takeIf { it.startsWith("youtube:") }?.removePrefix("youtube:")

/** Plays the music, also when the app is closed. Android's lock screen and headphones speak to its session. */
@OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService() {
    private var session: MediaSession? = null
    /** Songs in a row that did not play. */
    private var failures = 0
    private val background = Executors.newSingleThreadExecutor()

    override fun onCreate() {
        super.onCreate()
        Store.open(this)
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
        background.shutdown()
        super.onDestroy()
    }

    /** Between the app and its service, songs lose their address on the way, for safety. This puts it back. */
    private object KeepAddresses : MediaSession.Callback {
        override fun onAddMediaItems(session: MediaSession, controller: MediaSession.ControllerInfo, items: MutableList<MediaItem>) =
            com.google.common.util.concurrent.Futures.immediateFuture(items.map { mediaItem(songOf(it)) }.toMutableList())
    }

    /**
     * The last song has begun: puts more behind it, so that the user sees what comes and the music goes on. After a song from
     * YouTube these are similar ones, otherwise any from this phone.
     */
    private fun extend(player: Player) {
        val item = player.currentMediaItem ?: return
        if (!Store.keepsPlaying || player.repeatMode != Player.REPEAT_MODE_OFF || player.hasNextMediaItem() || extended == item.mediaId) return
        extended = item.mediaId
        val videoId = videoId(item)
        if (videoId == null) {
            player.addMediaItems(randomSongs(Store.phoneSongs, songOf(item), MoreSongs).map(::mediaItem))
            return
        }
        background.execute {
            val songs = runCatching { YouTube.page(InnerTube.radio(videoId)).songs }.getOrDefault(emptyList())
            mainExecutor.execute {
                // The user may have chosen something else meanwhile.
                if (session != null && player.currentMediaItem?.mediaId == item.mediaId && !player.hasNextMediaItem()) {
                    player.addMediaItems(songs.filter { it.videoId != videoId }.take(MoreSongs).map(::mediaItem))
                }
            }
        }
    }

    private var extended: String? = null

    private inner class Listener(private val player: Player) : Player.Listener {
        override fun onPlaybackStateChanged(state: Int) {
            if (state != Player.STATE_READY) return
            failures = 0
            extend(player)
            // YouTube says how loud its songs are, so that none is much louder than the others.
            val stream = videoId(player.currentMediaItem)?.let(YouTube::knownStream)
            player.volume = volumeForLoudness(stream?.loudness ?: 0.0).toFloat()
        }

        private var previous: MediaItem? = null

        override fun onMediaItemTransition(item: MediaItem?, reason: Int) {
            Log.i("Deck", "Now ${item?.mediaId}, reason $reason")
            // A song that was heard to its end counts as recently played.
            val done = previous
            if (reason == Player.MEDIA_ITEM_TRANSITION_REASON_AUTO && done != null) Store.change { set(songOf(done), Library.Kept.Recent, true) }
            previous = item
            extend(player)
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
