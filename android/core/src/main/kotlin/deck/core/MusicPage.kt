package deck.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/** An album, artist or playlist on YouTube Music. */
data class Card(val browseId: String, val title: String, val subtitle: String?, val imageUrl: String?) {
    val isArtist get() = browseId.startsWith("UC")
}

/** Any page of YouTube Music: search results, an album, an artist, a playlist, the charts or a radio. */
class MusicPage(
    /** Of albums, artists and playlists. */
    val title: String?, val subtitle: String?, val imageUrl: String?,
    /** In order, each once. */
    val songs: List<Song>, val cards: List<Card>,
    /** For [InnerTube.more]. Null at the end of the list. */
    val continuation: String?,
)

/** The smallest picture that is large enough for the player, or else the largest. */
private fun imageUrl(json: JsonElement?, path: String): String? {
    val images = json.list(path).filter { it.text("url") != null }
    fun width(image: JsonElement) = image.number("width") ?: 0.0
    return (images.filter { width(it) >= 300 }.minByOrNull(::width) ?: images.maxByOrNull(::width)).text("url")
}

private fun browseId(json: JsonElement?) = json.text("navigationEndpoint.browseEndpoint.browseId")

private class Byline(val artist: String?, val artistId: String?, val album: String?, val albumId: String?, val duration: Double)

/** What a line such as "Artist & Artist • Album • 3:45" says. */
private fun byline(runs: List<JsonElement>): Byline {
    val parts = runs.joinToString("") { it.text("text") ?: "" }.split(" \u2022 ")
    val album = runs.lastOrNull { browseId(it)?.startsWith("MPRE") == true }
    val artist = runs.firstOrNull { browseId(it)?.startsWith("UC") == true }
    return Byline(parts.first().ifEmpty { null }, browseId(artist), album.text("text"), browseId(album),
        if (parts.size > 1) secondsFromText(parts.last()) else 0.0)
}

private fun column(item: JsonElement, columns: String, renderer: String, index: Int) = item.list(columns).getOrNull(index).at(renderer)

/** A [Song] or a [Card], or null. */
private fun fromListItem(item: JsonElement): Any? {
    fun flex(index: Int) = column(item, "flexColumns", "musicResponsiveListItemFlexColumnRenderer", index)
    val title = flex(0).runs("text") ?: return null
    val image = imageUrl(item, "thumbnail.musicThumbnailRenderer.thumbnail.thumbnails")
    val videoId = item.text("playlistItemData.videoId")
    if (videoId.isNullOrEmpty()) return browseId(item)?.let { Card(it, title, flex(1).runs("text"), image) }
    val line = byline(flex(1).list("text.runs"))
    // Playlists have the album and the length in columns of their own.
    val album = flex(2).list("text.runs").lastOrNull { browseId(it)?.startsWith("MPRE") == true }
    val fixed = column(item, "fixedColumns", "musicResponsiveListItemFixedColumnRenderer", 0)
    return Song("youtube:$videoId", title, line.artist, album.text("text") ?: line.album,
        if (fixed != null) secondsFromText(fixed.runs("text")) else line.duration, 0.0, image, line.artistId, browseId(album) ?: line.albumId)
}

private fun fromTile(item: JsonElement): Card? {
    val image = imageUrl(item, "thumbnailRenderer.musicThumbnailRenderer.thumbnail.thumbnails")
    return Card(browseId(item) ?: return null, item.runs("title") ?: return null, item.runs("subtitle"), image)
}

private fun fromQueueItem(item: JsonElement): Song? {
    val videoId = item.text("videoId")?.ifEmpty { null } ?: return null
    val line = byline(item.list("longBylineText.runs"))
    return Song("youtube:$videoId", item.runs("title") ?: return null, line.artist, line.album, secondsFromText(item.runs("lengthText")), 0.0,
        imageUrl(item, "thumbnail.thumbnails"), line.artistId, line.albumId)
}

private val Headers = setOf("musicResponsiveHeaderRenderer", "musicImmersiveHeaderRenderer", "musicVisualHeaderRenderer")

/** Only lists that are pages of their own continue: not each row of an artist's page. */
private val Lists = setOf("musicShelfRenderer", "musicPlaylistShelfRenderer", "musicShelfContinuation",
    "musicPlaylistShelfContinuation", "playlistPanelRenderer", "playlistPanelContinuation")

/** YouTube moves its lists around, so this looks everywhere and follows no path. */
private class Collector {
    val songs = LinkedHashMap<String, Song>()
    val cards = LinkedHashMap<String, Card>()
    var header: JsonElement? = null
    var continuation: String? = null

    fun collect(json: JsonElement) {
        if (json is JsonArray) json.forEach(::collect)
        if (json !is JsonObject) return
        for ((key, value) in json) when (key) {
            "musicResponsiveListItemRenderer" -> add(fromListItem(value))
            "musicTwoRowItemRenderer" -> add(fromTile(value))
            "playlistPanelVideoRenderer" -> add(fromQueueItem(value))
            in Headers -> if (header.runs("title") == null) header = value
            "continuationItemRenderer" -> value.text("continuationEndpoint.continuationCommand.token")?.let { continuation = it }
            else -> {
                val more = if (key in Lists) value.list("continuations").firstOrNull() else null
                (more.text("nextContinuationData.continuation") ?: more.text("nextRadioContinuationData.continuation"))?.let { continuation = it }
                collect(value)
            }
        }
    }

    private fun add(item: Any?) {
        if (item is Song) songs.putIfAbsent(item.id, item)
        if (item is Card) cards.putIfAbsent(item.browseId, item)
    }
}

/** Throws if it is no reply of YouTube's. */
fun musicPageFromReply(reply: String): MusicPage {
    val found = Collector().apply { collect(replyObject(reply)) }
    val header = found.header
    val title = header.runs("title")
    // An album's artist, or who made the playlist.
    val albumArtist = header.runs("straplineTextOne")
    val subtitle = albumArtist ?: header.text("facepile.avatarStackViewModel.text.content") ?: header.runs("subtitle")
    val image = imageUrl(header, "thumbnail.musicThumbnailRenderer.thumbnail.thumbnails")
    var songs = found.songs.values.toList()
    // An album's songs do not repeat what its header says.
    if (albumArtist != null) songs = songs.map { it.copy(artist = it.artist ?: subtitle, album = it.album ?: title, imageUrl = it.imageUrl ?: image) }
    return MusicPage(title, subtitle, image, songs, found.cards.values.toList(), found.continuation)
}

/** What a link to YouTube or YouTube Music leads to. */
sealed interface LinkTarget {
    data class Video(val videoId: String) : LinkTarget
    data class Page(val browseId: String) : LinkTarget
}

private val Site = Regex("^(https?://)?([a-z]+\\.)?(youtube\\.com|youtu\\.be)/", RegexOption.IGNORE_CASE)

/** Null if it is no such link. A link to a song within a playlist gives the song. */
fun targetOfLink(link: String?): LinkTarget? {
    val address = link?.trim() ?: return null
    val site = Site.find(address)?.value ?: return null
    val path = address.removePrefix(site)
    fun query(name: String) = Regex("[?&]$name=([A-Za-z0-9_-]+)").find(address)?.groupValues?.get(1)
    val inPath = if (site.lowercase().endsWith("youtu.be/")) Regex("^([A-Za-z0-9_-]{11})") else Regex("^(?:shorts|embed)/([A-Za-z0-9_-]{11})")
    val video = query("v") ?: inPath.find(path)?.groupValues?.get(1)
    if (video?.length == 11) return LinkTarget.Video(video)
    query("list")?.let { return LinkTarget.Page("VL$it") }
    return Regex("^(?:browse|channel)/([A-Za-z0-9_-]+)").find(path)?.let { LinkTarget.Page(it.groupValues[1]) }
}
