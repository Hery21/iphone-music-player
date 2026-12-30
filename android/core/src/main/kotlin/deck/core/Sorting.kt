package deck.core

import java.text.Normalizer
import java.util.Locale

/** Songs of one album or artist. `detail` is an album's artist, and null for an artist. */
class Group(val name: String, val detail: String?, val songs: List<Song>)

private val Accents = Regex("[\\u0300-\\u036f]")

/** Lower case, without accents. */
private fun folded(text: String?): String {
    val lower = (text ?: "").lowercase(Locale.ROOT)
    return if (lower.all { it.code < 128 }) lower else Normalizer.normalize(lower, Normalizer.Form.NFD).replace(Accents, "")
}

private fun sortName(name: String) = folded(name).trim { !it.isLetterOrDigit() }.removePrefix("the ")

/** The letter to list a name under: "A" to "Z", or "#". */
fun sectionOfName(name: String): String = sortName(name).firstOrNull()?.takeIf { it in 'a'..'z' }?.uppercase() ?: "#"

/** By name, without regard to case, accents, or a leading "The". Names that begin with no letter come last. */
private fun <T> sortedByName(objects: List<T>, name: (T) -> String): List<T> =
    objects.map { (if (sectionOfName(name(it)) == "#") "1" else "0") + sortName(name(it)) to it }.sortedBy { it.first }.map { it.second }

fun songsByTitle(songs: List<Song>) = sortedByName(songs) { it.title }

private fun groups(songs: List<Song>, name: (Song) -> String?): List<Pair<String, List<Song>>> =
    songs.filter { !name(it).isNullOrEmpty() }.groupBy { folded(name(it)) }.values.map { name(it.first())!! to it }

/** Songs without an album are left out. An album keeps the order of `songs`. */
fun albumsOf(songs: List<Song>): List<Group> = sortedByName(groups(songs) { it.album }.map { (name, songs) ->
    val isOneArtist = songs.distinctBy { folded(it.artist) }.size == 1
    Group(name, if (isOneArtist) songs.first().artist else "Several artists", songs)
}) { it.name }

fun artistsOf(songs: List<Song>): List<Group> =
    sortedByName(groups(songs) { it.artist }.map { (name, songs) -> Group(name, null, songs) }) { it.name }

/** Up to `count` songs in random order, without `song`. */
fun randomSongs(songs: List<Song>, song: Song?, count: Int): List<Song> = songs.filter { it != song }.shuffled().take(count)

/** Songs with every word of the query in the title, artist or album. All songs if it has no words. */
fun songsMatching(songs: List<Song>, query: String): List<Song> {
    val words = folded(query).split(Regex("\\s+")).filter { it.isNotEmpty() }
    return songs.filter { song ->
        val text = folded("${song.title} ${song.artist ?: ""} ${song.album ?: ""}")
        words.all { it in text }
    }
}
