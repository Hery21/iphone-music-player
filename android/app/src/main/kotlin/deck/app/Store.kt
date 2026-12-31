package deck.app

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import deck.core.Library
import deck.core.Shelf
import deck.core.Song
import java.io.File
import kotlin.math.ceil
import org.json.JSONArray
import org.json.JSONObject

/**
 * What the user keeps and chose. The screens and the player's service are in the same process and share it.
 * Change it on the main thread only.
 */
object Store {
    private lateinit var context: Context
    lateinit var library: Library
        private set
    var phoneSongs by mutableStateOf<List<Song>>(emptyList())
    var isPlaying by mutableStateOf(false)
    /** Counts the changes to the library and the settings, so that screens showing them are drawn again. */
    var changes by mutableIntStateOf(0)
        private set
    private var savedBytes by mutableLongStateOf(0)

    fun open(context: Context) {
        if (this::library.isInitialized) return
        this.context = context.applicationContext
        library = Library(File(context.filesDir, "library.json"))
        Report.open(this.context)
        EqualizerProcessor.gains = equalizer
        measure()
    }

    fun change(change: Library.() -> Unit) {
        library.change()
        changes++
        measure()
    }

    // Songs saved from YouTube

    fun savedFile(song: Song, extension: String) = File(context.filesDir, "saved/${song.videoId}.$extension")

    private fun measure() {
        savedBytes = File(context.filesDir, "saved").listFiles()?.sumOf { it.length() } ?: 0
    }

    fun removeSaved(songs: List<Song>) {
        for (song in songs) for (extension in listOf("m4a", "jpg")) savedFile(song, extension).delete()
        change { songs.forEach { set(it, Library.Kept.Saved, false) } }
    }

    /** The address of a song's cover: on this phone if it is saved, so that it shows without the internet. */
    fun coverOf(song: Song): String? {
        if (song.videoId == null || !library.has(song, Library.Kept.Saved)) return song.imageUrl
        val file = savedFile(song, "jpg")
        return if (file.exists()) "file://${file.path}" else song.imageUrl
    }

    // Settings

    private val settings get() = context.getSharedPreferences("settings", Context.MODE_PRIVATE)

    private fun keep(write: android.content.SharedPreferences.Editor.() -> Unit) {
        settings.edit().apply(write).apply()
        changes++
    }

    var isLight: Boolean
        get() = changes.let { settings.getBoolean("light", false) }
        set(value) = keep { putBoolean("light", value) }

    /** See [Look]. */
    var look: Int
        get() = changes.let { settings.getInt("look", Look.Tape).coerceIn(Look.Tape, Look.Classic) }
        set(value) = keep { putInt("look", value) }

    var keepsPlaying: Boolean
        get() = changes.let { settings.getBoolean("keepsPlaying", true) }
        set(value) = keep { putBoolean("keepsPlaying", value) }

    /** In seconds. 0 is off. */
    var crossfade: Int
        get() = changes.let { settings.getInt("crossfade", 4) }
        set(value) = keep { putInt("crossfade", value) }

    /** Decibels for each band. */
    var equalizer: List<Int>
        get() = changes.let { settings.getString("equalizer", null)?.split(',')?.mapNotNull { it.toIntOrNull() }?.takeIf { it.size == 5 } ?: List(5) { 0 } }
        set(value) {
            EqualizerProcessor.gains = value
            keep { putString("equalizer", value.joinToString(",")) }
        }

    var searches: List<String>
        get() = changes.let { settings.getString("searches", "")!!.lines().filter { it.isNotEmpty() } }
        set(value) = keep { putString("searches", value.take(8).joinToString("\n")) }

    fun shelf() = Shelf(phoneSongs, library, searches, isLight, keepsPlaying, look, isPlaying, Saver.saving, savedBytes, equalizer, crossfade, Sleep.text)
}

/** Lets the music stop by itself. */
object Sleep {
    private var end by mutableLongStateOf(0)
    var afterSong by mutableStateOf(false)
        private set

    fun after(minutes: Int) {
        afterSong = false
        end = System.currentTimeMillis() + minutes * 60_000L
    }

    fun afterThisSong() {
        end = 0
        afterSong = true
    }

    fun off() {
        end = 0
        afterSong = false
    }

    fun isOver() = end != 0L && System.currentTimeMillis() >= end

    val text get() = if (afterSong) "After this song" else if (end == 0L) "Off" else "${ceil((end - System.currentTimeMillis()) / 60_000.0).toInt()} min"
}

/** The songs that were playing, for the next time the app is opened. */
object KeptQueue {
    private fun file(context: Context) = File(context.filesDir, "queue.json")

    fun write(context: Context, songs: List<Song>, position: Long) {
        val json = JSONObject().put("position", position).put("songs", JSONArray(songs.map { it.toText() }))
        val part = File(context.filesDir, "queue.part")
        part.writeText(json.toString())
        part.renameTo(file(context))
    }

    fun read(context: Context): Pair<List<Song>, Long>? = runCatching {
        val json = JSONObject(file(context).readText())
        val songs = json.getJSONArray("songs")
        List(songs.length()) { Song.fromText(songs.getString(it)) }.filterNotNull().ifEmpty { null }?.let { it to json.getLong("position") }
    }.getOrNull()
}
