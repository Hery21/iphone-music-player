package deck.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import deck.core.Library
import deck.core.SavedAudio
import deck.core.Saving
import deck.core.Song
import deck.core.YouTubeException
import deck.core.piecesOfPlaylist
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/** Saves songs from YouTube Music to the phone, one after the other. Use it on the main thread only. */
object Saver {
    private const val MaxBytes = 100_000_000L
    /** After this many in a row that did not work, the others would not either. */
    private const val MaxFailures = 3

    var saving by mutableStateOf(Saving())
        private set
    private val main = Handler(Looper.getMainLooper())
    private val background = Executors.newSingleThreadExecutor()
    private var failures = 0
    var onChange: () -> Unit = {}

    fun save(context: Context, songs: List<Song>) {
        val wanted = songs.filter { Store.shelf().canSave(it) }.distinct()
        if (wanted.isEmpty()) return
        failures = 0
        saving = Saving(saving.waiting + wanted, saving.song, saving.progress)
        // Android stops apps that are not seen, unless a service says what they are doing.
        context.startForegroundService(Intent(context, SaveService::class.java))
        if (saving.song == null) next()
    }

    fun stop() {
        saving = Saving(problem = saving.problem)
        onChange()
    }

    private fun next(problem: String? = saving.problem) {
        val song = saving.waiting.firstOrNull()
        saving = Saving(saving.waiting.drop(1), song, 0.0, problem)
        onChange()
        if (song == null) return
        background.execute {
            val result = runCatching { fetch(song) }
            main.post {
                // Stopped meanwhile.
                if (saving.song != song) {
                    Store.savedFile(song, "m4a").takeIf { !Store.library.has(song, Library.Kept.Saved) }?.delete()
                    return@post
                }
                result.onSuccess { saved ->
                    Report.log("Saved \"${song.title}\": ${saved.duration.toInt()} s")
                    failures = 0
                    Store.change { set(saved, Library.Kept.Saved, true) }
                    next(null)
                }.onFailure { error ->
                    Report.log("Not saved \"${song.title}\": ${error.message}")
                    YouTube.forget(song.videoId!!)
                    val problem = "${song.title}: ${error.message ?: "it did not work"}"
                    val isHopeless = ++failures >= MaxFailures || (error as? YouTubeException)?.isBotCheck == true
                    if (isHopeless) saving = Saving(emptyList(), song)
                    next(problem)
                }
            }
        }
    }

    /** Waits for the internet, so only in the background. */
    private fun fetch(song: Song): Song {
        val stream = YouTube.stream(song.videoId!!)
        if (!stream.isSoundOnly) throw YouTubeException("YouTube has no sound without picture for it")
        val audio = SavedAudio()
        val pieces = piecesOfPlaylist(YouTube.fetch(stream.url).decodeToString(), stream.url)
        var bytes = 0L
        pieces.forEachIndexed { index, piece ->
            if (saving.song != song) throw YouTubeException("Stopped")
            val data = YouTube.fetch(piece)
            audio.add(data)
            bytes += data.size
            if (bytes > MaxBytes) throw YouTubeException("It is too long to be saved")
            if (index % 5 == 4) main.post {
                if (saving.song == song) {
                    saving = Saving(saving.waiting, song, (index + 1.0) / pieces.size, saving.problem)
                    onChange()
                }
            }
        }
        // A song without its cover is better than none.
        val cover = song.imageUrl?.let { url -> runCatching { jpeg(YouTube.fetch(url)) }.getOrNull() }
        val file = Store.savedFile(song, "m4a")
        file.parentFile!!.mkdirs()
        // Under another name until it is whole.
        val part = File(file.path + ".part")
        part.outputStream().buffered().use { audio.write(it, song.title, song.artist, song.album, cover) }
        cover?.let { Store.savedFile(song, "jpg").writeBytes(it) }
        if (!part.renameTo(file)) throw YouTubeException("The phone could not write the file")
        return song.copy(duration = if (song.duration > 0) song.duration else audio.duration, loudness = stream.loudness)
    }

    private fun jpeg(picture: ByteArray): ByteArray? = BitmapFactory.decodeByteArray(picture, 0, picture.size)?.let { bitmap ->
        ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.JPEG, 85, it) }.toByteArray()
    }
}

/** Keeps the app going while songs are saved, and says so in a notification. */
class SaveService : Service() {
    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        getSystemService(NotificationManager::class.java).createNotificationChannel(NotificationChannel("saving", "Saving songs", NotificationManager.IMPORTANCE_LOW))
        startForeground(2, notification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        Saver.onChange = ::show
        show()
        return START_NOT_STICKY
    }

    private fun show() {
        if (Saver.saving.count == 0) return stopSelf()
        getSystemService(NotificationManager::class.java).notify(2, notification())
    }

    private fun notification(): Notification {
        val saving = Saver.saving
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        return Notification.Builder(this, "saving").setSmallIcon(R.drawable.saving).setContentTitle("Saving ${saving.song?.title ?: "songs"}")
            .setContentText(if (saving.waiting.isEmpty()) null else "${saving.waiting.size} more after it")
            .setProgress(100, (saving.progress * 100).toInt(), false).setOnlyAlertOnce(true).setOngoing(true).setContentIntent(open).build()
    }

    override fun onDestroy() {
        Saver.onChange = {}
        super.onDestroy()
    }

    /** Android lets such a service run for some hours a day. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        Saver.stop()
        stopSelf()
    }
}
