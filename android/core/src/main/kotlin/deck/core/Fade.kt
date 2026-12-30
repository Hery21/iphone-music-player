package deck.core

import kotlin.math.PI
import kotlin.math.sin

/** Shorter than this, in seconds, it would only sound like a mistake. */
private const val ShortestFade = 0.5

/**
 * How long the end of a song and the beginning of the next sound together, in seconds, if the user wants `wanted`. Short songs
 * get less. 0 for songs of one album in its order, which may belong together.
 */
fun fadeBetween(song: Song?, duration: Double, next: Song?, shuffled: Boolean, wanted: Double): Double {
    if (song == null || next == null || duration <= 0) return 0.0
    if (!shuffled && !song.album.isNullOrEmpty() && song.album == next.album) return 0.0
    val shorter = if (next.duration > 0) minOf(duration, next.duration) else duration
    val fade = minOf(wanted, shorter / 3)
    return if (fade < ShortestFade) 0.0 else fade
}

/** The volume, from 0 to 1, of a song that is `seconds` away from silence. Two songs together stay about equally loud. */
fun fadeGain(seconds: Double, fade: Double): Double = if (fade <= 0) 1.0 else sin((seconds / fade).coerceIn(0.0, 1.0) * PI / 2)
