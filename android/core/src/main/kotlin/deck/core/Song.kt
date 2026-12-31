package deck.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

/**
 * A song, wherever it is. Its ID says where: "phone:123" is in the phone's own music, "youtube:abc" is on YouTube Music.
 * Songs are equal if their IDs are.
 */
class Song(
    val id: String,
    val title: String,
    val artist: String? = null,
    val album: String? = null,
    /** In seconds. 0 if not known. */
    val duration: Double = 0.0,
    /** See [volumeForLoudness]. 0 if not known. */
    val loudness: Double = 0.0,
    /** A picture on the internet. */
    val imageUrl: String? = null,
    /** The pages of its artist and album on YouTube Music. */
    val artistId: String? = null,
    val albumId: String? = null,
) {
    /** Null unless the song is on YouTube Music. */
    val videoId: String? get() = if (id.startsWith("youtube:")) id.removePrefix("youtube:") else null

    fun copy(
        artist: String? = this.artist, album: String? = this.album, duration: Double = this.duration,
        loudness: Double = this.loudness, imageUrl: String? = this.imageUrl,
    ) = Song(id, title, artist, album, duration, loudness, imageUrl, artistId, albumId)

    /** For the library's file, in the same words as on the iPhone. */
    fun toJson(): JsonObject = buildJsonObject {
        val texts = listOf("songID" to id, "title" to title, "artist" to artist, "album" to album,
            "imageURL" to imageUrl, "artistID" to artistId, "albumID" to albumId)
        for ((key, value) in texts) if (value != null) put(key, JsonPrimitive(value))
        if (duration > 0) put("duration", JsonPrimitive(duration))
        if (loudness != 0.0) put("loudness", JsonPrimitive(loudness))
    }

    /** For keeping a song as text: see [fromText]. */
    fun toText(): String = toJson().toString()

    override fun equals(other: Any?) = other is Song && other.id == id
    override fun hashCode() = id.hashCode()
    override fun toString() = "$title ($id)"

    companion object {
        /** From [toText]. */
        fun fromText(text: String?): Song? = text?.let { fromJson(jsonOrNull(it)) }

        fun youTube(videoId: String, title: String) = Song("youtube:$videoId", title)

        /** Null without ID or title. */
        fun fromJson(json: JsonElement?): Song? {
            return Song(
                json.text("songID") ?: return null, json.text("title") ?: return null, json.text("artist"), json.text("album"),
                json.number("duration") ?: 0.0, json.number("loudness") ?: 0.0, json.text("imageURL"), json.text("artistID"), json.text("albumID"),
            )
        }
    }
}
