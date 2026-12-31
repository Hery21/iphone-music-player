package deck.app

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import deck.core.Library
import deck.core.Shelf
import deck.core.Song
import java.io.File

/**
 * What the user keeps and chose. The screens and the player's service are in the same process and share it.
 * Use it on the main thread only.
 */
object Store {
    private lateinit var context: Context
    lateinit var library: Library
        private set
    var phoneSongs by mutableStateOf<List<Song>>(emptyList())
    /** Counts the changes to the library, so that screens showing it are drawn again. */
    var changes by mutableIntStateOf(0)
        private set

    fun open(context: Context) {
        if (this::library.isInitialized) return
        this.context = context.applicationContext
        library = Library(File(context.filesDir, "library.json"))
    }

    fun change(change: Library.() -> Unit) {
        library.change()
        changes++
    }

    private val settings get() = context.getSharedPreferences("settings", Context.MODE_PRIVATE)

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

    var searches: List<String>
        get() = changes.let { settings.getString("searches", "")!!.lines().filter { it.isNotEmpty() } }
        set(value) = keep { putString("searches", value.take(8).joinToString("\n")) }

    private fun keep(write: android.content.SharedPreferences.Editor.() -> Unit) {
        settings.edit().apply(write).apply()
        changes++
    }

    var isPlaying by mutableStateOf(false)

    fun shelf() = Shelf(phoneSongs, library, searches, isLight, keepsPlaying, look, isPlaying)
}
