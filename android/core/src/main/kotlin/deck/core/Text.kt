package deck.core

import java.util.Locale

/** "3:45" or "1:02:03". */
fun timeText(seconds: Double): String {
    val total = if (seconds > 0) seconds.toLong() else 0
    return if (total < 3600) "%d:%02d".format(Locale.ROOT, total / 60, total % 60)
    else "%d:%02d:%02d".format(Locale.ROOT, total / 3600, total / 60 % 60, total % 60)
}

private val Time = Regex("[0-9]+(:[0-5][0-9]){1,2}")

/** Seconds in a text like those. 0 for any other text. */
fun secondsFromText(text: String?): Double {
    if (text == null || !Time.matches(text)) return 0.0
    return text.split(':').fold(0.0) { seconds, part -> seconds * 60 + part.toDouble() }
}

/** "1 song" or "24 songs". */
fun countText(count: Int, noun: String) = "$count $noun${if (count == 1) "" else "s"}"

/** A number that is always the same for a name, to give it colours of its own: the same as on the iPhone. */
fun numberOfName(name: String?): UInt = (name ?: "").fold(0u) { number, character -> number * 31u + character.code.toUInt() }

/** "340 MB" or "1.2 GB". */
fun sizeText(bytes: Long): String {
    val megabytes = bytes / 1e6
    return if (megabytes >= 1000) "%.1f GB".format(Locale.ROOT, megabytes / 1000) else "%.0f MB".format(Locale.ROOT, megabytes)
}
