package deck.core

import java.net.URI
import java.util.Base64
import kotlin.math.pow
import kotlinx.serialization.json.JsonElement

/** Where YouTube says a song can be played from. */
class PlayerInfo(
    /** The HLS master playlist. It contains the user's IP address: never log it. */
    val playlistUrl: String,
    /** The original sound of a video that has dubs. */
    val audioTrackId: String?,
    /** How much louder than YouTube's usual level the song is, in decibels. Negative if it is quieter. */
    val loudness: Double,
    /** Of the AAC sound. 0 if not known. */
    val bitsPerSecond: Double,
)

/** The volume, from 0 to 1, that brings a song of this loudness to the usual level. Quiet songs stay as they are. */
fun volumeForLoudness(loudness: Double) = if (loudness > 0) 10.0.pow(-minOf(loudness, 20.0) / 20) else 1.0

/** Whether a format's `xtags` say that it is the original sound and not a dub: pairs of names and values, as a protobuf in Base64. */
private fun isOriginal(xtags: String?): Boolean {
    val bytes = runCatching { Base64.getUrlDecoder().decode((xtags ?: return false).trimEnd('=')) }.getOrNull() ?: return false
    // Each name and value follows a byte for its field and one for its length.
    return "acont\u0012\u0008original" in String(bytes, Charsets.ISO_8859_1)
}

private fun originalTrack(formats: List<JsonElement>): String? {
    val tracks = formats.filter { it.text("audioTrack.id") != null }
    val track = tracks.firstOrNull { isOriginal(it.text("xtags")) } ?: tracks.lastOrNull { it.isTrue("audioTrack.audioIsDefault") }
    return track.text("audioTrack.id")
}

/** Throws YouTube's reason if it refuses the song. */
fun playerInfoFromReply(reply: String): PlayerInfo {
    val json = replyObject(reply)
    val status = json.text("playabilityStatus.status") ?: "Unknown status"
    if (status != "OK") {
        val reason = json.text("playabilityStatus.reason")
        // Songs for adults also want a login, but say so, and only they are refused. After a robot check every song is.
        throw YouTubeException("$status: ${reason ?: "no reason given"}", status == "LOGIN_REQUIRED" && (reason == null || "bot" in reason))
    }
    val playlist = json.text("streamingData.hlsManifestUrl") ?: throw YouTubeException("YouTube sent no HLS playlist")
    val formats = json.list("streamingData.adaptiveFormats")
    // 140 is the AAC sound that we play.
    val sound = formats.lastOrNull { it.number("itag") == 140.0 }
    return PlayerInfo(playlist, originalTrack(formats), sound.number("loudnessDb") ?: 0.0,
        sound.number("averageBitrate") ?: sound.number("bitrate") ?: 0.0)
}

/** The value of an attribute in an HLS line, without quotes. */
private fun attribute(line: String, name: String) =
    Regex("[:,]$name=(\"[^\"]*\"|[^,]*)").find(line)?.groupValues?.get(1)?.trim('"')

/** The address of the playlist with only sound (AAC), found in the HLS master playlist from `masterUrl`. Null if there is none. */
fun soundPlaylistUrl(master: String, masterUrl: String, audioTrackId: String?): String? {
    val sounds = master.lines().filter {
        it.startsWith("#EXT-X-MEDIA:") && attribute(it, "TYPE") == "AUDIO" && !attribute(it, "URI").isNullOrEmpty()
    }
    // The right language matters more than the quality. Group 234 is the better of YouTube's two AAC versions.
    val best = sounds.maxByOrNull { line ->
        (if (audioTrackId != null && attribute(line, "YT-EXT-AUDIO-CONTENT-ID") == audioTrackId) 2 else 0) +
            (if (attribute(line, "GROUP-ID") == "234") 1 else 0)
    } ?: return null
    return URI(masterUrl).resolve(attribute(best, "URI")!!).toString()
}
