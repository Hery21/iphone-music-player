package deck.core

import java.net.URLEncoder
import kotlin.math.abs
import kotlinx.serialization.json.JsonArray

/** One line of a song's words. `time` is when it is sung, in seconds, or null if not known. The text is empty where only music plays. */
data class LyricLine(val text: String, val time: Double?)

/** The time in a tag such as "01:23.45". Null for others, such as "ar:Name". */
private fun timeInTag(tag: String): Double? {
    val parts = tag.split(':')
    if (parts.size < 2) return null
    return parts.fold(0.0) { time, part ->
        if (part.any { it !in '0'..'9' && it != '.' }) return null
        time * 60 + (part.toDoubleOrNull() ?: return null)
    }
}

/** Reads lyrics as LRC ("[01:23.45]words") or as plain text, in order of time if they have times. Empty if there are no words. */
fun lyricsFromText(text: String?): List<LyricLine> {
    val timed = mutableListOf<LyricLine>()
    val plain = mutableListOf<LyricLine>()
    var offset = 0.0
    for (line in (text ?: "").lines()) {
        var rest = line
        val times = mutableListOf<Double>()
        var isInfo = false
        // A line that is sung more than once has several times.
        while (rest.startsWith("[") && "]" in rest) {
            val tag = rest.substring(1, rest.indexOf(']'))
            val time = timeInTag(tag)
            if (time != null) {
                times += time
            } else if (":" in tag) {
                if (tag.startsWith("offset:")) offset = (tag.substring(7).trim().toDoubleOrNull() ?: 0.0) / 1000
                isInfo = true
            } else {
                break // "[Chorus]" is text.
            }
            rest = rest.substring(rest.indexOf(']') + 1)
        }
        times.mapTo(timed) { LyricLine(rest.trim(), it) }
        if (times.isEmpty() && !isInfo) plain += LyricLine(rest.trim(), null)
    }
    // A positive offset means earlier.
    if (timed.isNotEmpty()) return timed.map { it.copy(time = maxOf(0.0, it.time!! - offset)) }.sortedBy { it.time }
    return plain.dropWhile { it.text.isEmpty() }.dropLastWhile { it.text.isEmpty() }
}

/** The place of the line that is sung at `time`. Null before the first one, or if the lines have no times. */
fun lyricLineAt(lines: List<LyricLine>, time: Double): Int? =
    lines.indexOfLast { it.time != null && it.time <= time }.takeIf { it >= 0 }

/** Without additions such as "(feat. Ann)" or "[Remastered 2009]", which LRCLib may not have in its title. */
private fun plainTitle(title: String) = title.replace(Regex("\\s*[(\\[].*"), "").ifEmpty { title }

private fun escaped(text: String) = URLEncoder.encode(text, "UTF-8").replace("+", "%20").replace("*", "%2A").replace("%7E", "~")

/** Searches LRCLib, a free collection of lyrics, for a song. */
fun lyricsUrl(title: String, artist: String?): String {
    val url = "https://lrclib.net/api/search?track_name=${escaped(plainTitle(title))}"
    // Only the first of several artists.
    return if (artist.isNullOrEmpty()) url else "$url&artist_name=${escaped(artist.substringBefore(" & ").substringBefore(", "))}"
}

/**
 * The text for [lyricsFromText], from the search result that fits a song of `duration` seconds best: with times if possible, and
 * not another version of another length. `duration` may be 0. Null if nothing fits.
 */
fun lyricsTextFromReply(reply: String, duration: Double): String? {
    val results = jsonOrNull(reply) as? JsonArray ?: return null
    for (key in listOf("syncedLyrics", "plainLyrics")) {
        fun difference(length: Double?) = if (duration > 0 && length != null) abs(length - duration) else 0.0
        val fitting = results.filter { !it.text(key).isNullOrEmpty() && difference(it.number("duration")) < 4 }
        fitting.minByOrNull { difference(it.number("duration")) }?.let { return it.text(key) }
    }
    return null
}
