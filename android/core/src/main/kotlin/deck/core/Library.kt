package deck.core

import java.io.File
import java.util.UUID
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/** A playlist made in this app. */
data class Playlist(val id: String, val name: String, val songs: List<Song>)

/** What the user keeps, in one JSON file that every change saves, in the same words as on the iPhone. The phone's own songs are not in it. */
class Library(private val file: File) {
    enum class Kept(internal val key: String) { Favourites("favourites"), Recent("recent"), Saved("saved") }

    private val lists = mutableMapOf<Kept, List<Song>>()
    var playlists = listOf<Playlist>()
        private set
    /** Albums and playlists on YouTube Music that the user keeps, last added first. */
    var cards = listOf<Card>()
        private set

    init {
        val text = if (file.exists()) file.readText() else null
        val json = text?.let { jsonOrNull(it) as? JsonObject }
        // A damaged file is kept beside it.
        if (text != null && json == null) file.renameTo(File(file.path + ".bad"))
        for (kind in Kept.entries) lists[kind] = songsOf(json, kind.key)
        playlists = json.list("playlists").mapNotNull {
            Playlist(it.text("id") ?: return@mapNotNull null, it.text("name") ?: return@mapNotNull null, songsOf(it, "songs"))
        }
        cards = json.list("cards").mapNotNull {
            Card(it.text("browseID") ?: return@mapNotNull null, it.text("title") ?: return@mapNotNull null, it.text("subtitle"), it.text("imageURL"))
        }
    }

    private fun songsOf(json: JsonElement?, key: String) = json.list(key).mapNotNull(Song::fromJson)

    fun songs(kind: Kept): List<Song> = lists.getValue(kind)

    fun has(song: Song, kind: Kept) = song in songs(kind)

    /** Puts the song first in the list, or takes it out. */
    fun set(song: Song, kind: Kept, isIn: Boolean) {
        var songs = songs(kind) - song
        if (isIn) songs = listOf(song) + songs
        lists[kind] = if (kind == Kept.Recent) songs.take(MaxRecent) else songs
        save()
    }

    fun playlist(id: String) = playlists.firstOrNull { it.id == id }

    /** Null if the name is empty. */
    fun add(name: String, songs: List<Song> = emptyList()): Playlist? {
        val trimmed = name.trim().ifEmpty { return null }
        val playlist = Playlist(UUID.randomUUID().toString(), trimmed, songs)
        playlists = playlists + playlist
        save()
        return playlist
    }

    private fun change(id: String, change: (Playlist) -> Playlist) {
        playlists = playlists.map { if (it.id == id) change(it) else it }
        save()
    }

    fun rename(id: String, name: String) {
        if (name.isNotBlank()) change(id) { it.copy(name = name.trim()) }
    }

    fun delete(id: String) {
        playlists = playlists.filter { it.id != id }
        save()
    }

    fun addSongs(id: String, songs: List<Song>) = change(id) { it.copy(songs = it.songs + songs) }

    fun removeSong(id: String, index: Int) = change(id) {
        if (index in it.songs.indices) it.copy(songs = it.songs.filterIndexed { i, _ -> i != index }) else it
    }

    fun moveSong(id: String, from: Int, to: Int) = change(id) {
        if (from !in it.songs.indices || to !in it.songs.indices) it
        else it.copy(songs = it.songs.toMutableList().apply { add(to, removeAt(from)) })
    }

    fun hasCard(browseId: String) = cards.any { it.browseId == browseId }

    fun setCard(card: Card, kept: Boolean) {
        cards = cards.filter { it.browseId != card.browseId }
        if (kept) cards = listOf(card) + cards
        save()
    }

    private fun save() {
        fun songs(songs: List<Song>) = JsonArray(songs.map { it.toJson() })
        fun words(vararg pairs: Pair<String, String?>) =
            pairs.mapNotNull { (key, value) -> value?.let { key to JsonPrimitive(it) } }.toMap<String, JsonElement>()
        val json = Kept.entries.associate { it.key to songs(songs(it)) as JsonElement } + mapOf(
            "playlists" to JsonArray(playlists.map { JsonObject(words("id" to it.id, "name" to it.name) + ("songs" to songs(it.songs))) }),
            "cards" to JsonArray(cards.map { JsonObject(words("browseID" to it.browseId, "title" to it.title, "subtitle" to it.subtitle, "imageURL" to it.imageUrl)) }),
        )
        // Written beside it first, so that a crash never leaves half a file.
        val part = File(file.path + ".part")
        part.writeText(JsonObject(json).toString())
        part.renameTo(file)
    }

    private companion object {
        const val MaxRecent = 200
    }
}
