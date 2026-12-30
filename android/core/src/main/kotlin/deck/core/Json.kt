package deck.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.doubleOrNull

/** YouTube refused, or sent something else than expected. The message is for the user. */
class YouTubeException(message: String, val isBotCheck: Boolean = false) : Exception(message)

internal fun jsonOrNull(text: String): JsonElement? = runCatching { Json.parseToJsonElement(text) }.getOrNull()

internal fun replyObject(reply: String): JsonObject =
    jsonOrNull(reply) as? JsonObject ?: throw YouTubeException("YouTube sent an unexpected reply")

/** What is at a path such as "a.b.c", or null if anything on the way is missing or of another kind. */
internal fun JsonElement?.at(path: String): JsonElement? =
    path.split('.').fold(this) { json, key -> (json as? JsonObject)?.get(key) }

internal fun JsonElement?.list(path: String): List<JsonElement> = at(path) as? JsonArray ?: emptyList()

internal fun JsonElement?.text(path: String): String? = (at(path) as? JsonPrimitive)?.takeIf { it.isString }?.content

internal fun JsonElement?.number(path: String): Double? = (at(path) as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull

internal fun JsonElement?.isTrue(path: String): Boolean = (at(path) as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull == true

/** YouTube's texts come in pieces, called runs. Null if there are none. */
internal fun JsonElement?.runs(path: String): String? {
    val runs = at(path) as? JsonObject ?: return null
    if (runs["runs"] !is JsonArray) return runs.text("simpleText")
    return runs.list("runs").joinToString("") { it.text("text") ?: "" }.ifEmpty { null }
}
