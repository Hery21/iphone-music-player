package deck.core

import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject

/** A request to be sent by POST. */
class Request(val url: String, val headers: Map<String, String>, val body: String)

enum class SearchFilter(internal val code: String) {
    // YouTube's own codes for its filters.
    Songs("EgWKAQIIAQ=="), Albums("EgWKAQIYAQ=="), Artists("EgWKAQIgAQ=="), Playlists("EgWKAQIoAQ==")
}

/**
 * Requests to YouTube's private "InnerTube" API, signed out. Players are asked for as the visionOS app, whose stream URLs need no
 * signature or token. Lists are asked for as YouTube Music's website. The same as Sources/Core/YTInnerTube.m: keep them in step.
 */
object InnerTube {
    /** What YouTube expects with the player request and with its streams. */
    const val userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"
    const val chartsPage = "FEmusic_charts"
    const val newAlbumsPage = "FEmusic_new_releases_albums"

    private val playerClient = mapOf(
        "clientName" to "VISIONOS", "clientVersion" to "1.02", "deviceMake" to "Apple", "deviceModel" to "RealityDevice17,1",
        "osName" to "visionOS", "osVersion" to "26.5.23O471", "userAgent" to userAgent, "hl" to "en", "gl" to "US",
    )
    private val musicClient = mapOf("clientName" to "WEB_REMIX", "clientVersion" to "1.20261006.10.00", "hl" to "en", "gl" to "US")

    private fun request(clientId: String, client: Map<String, String>, endpoint: String, visitor: String?, parameters: Map<String, Any>): Request {
        val whole = if (visitor == null) client else client + ("visitorData" to visitor)
        val body = buildJsonObject {
            put("context", JsonObject(mapOf("client" to JsonObject(whole.mapValues { JsonPrimitive(it.value) }))))
            for ((key, value) in parameters) put(key, if (value is Boolean) JsonPrimitive(value) else JsonPrimitive(value.toString()))
        }
        val headers = mapOf(
            "Content-Type" to "application/json", "User-Agent" to userAgent,
            "X-YouTube-Client-Name" to clientId, "X-YouTube-Client-Version" to client.getValue("clientVersion"),
        )
        return Request("https://youtubei.googleapis.com/youtubei/v1/$endpoint?prettyPrint=false",
            if (visitor == null) headers else headers + ("X-Goog-Visitor-Id" to visitor), body.toString())
    }

    private fun music(endpoint: String, vararg parameters: Pair<String, Any>) = request("67", musicClient, endpoint, null, mapOf(*parameters))

    /** Asks for an anonymous visitor ID, which the player request needs. */
    fun visitor() = request("101", playerClient, "visitor_id", null, emptyMap())

    fun visitorFromReply(reply: String): String =
        replyObject(reply).text("responseContext.visitorData") ?: throw YouTubeException("YouTube sent no visitor ID")

    /** Asks how to play a song. [playerInfoFromReply] reads the reply. */
    fun player(videoId: String, visitor: String) = request("101", playerClient, "player", visitor,
        mapOf("videoId" to videoId, "contentCheckOk" to true, "racyCheckOk" to true))

    // Pages of YouTube Music. musicPageFromReply reads the replies.

    fun search(query: String, filter: SearchFilter) = music("search", "query" to query, "params" to filter.code)

    /** An album, artist or playlist, or one of the pages above. */
    fun browse(browseId: String) = music("browse", "browseId" to browseId)

    /** Songs that go with this one. */
    fun radio(videoId: String) = music("next", "videoId" to videoId, "playlistId" to "RDAMVM$videoId", "isAudioOnly" to true)

    /** What comes after a page that `request` brought. */
    fun more(request: Request, continuation: String) =
        music(request.url.substringBefore('?').substringAfterLast('/'), "continuation" to continuation)
}
