package deck.app

import deck.core.InnerTube
import deck.core.MusicPage
import deck.core.Request
import deck.core.YouTubeException
import deck.core.musicPageFromReply
import deck.core.playerInfoFromReply
import deck.core.soundPlaylistUrl
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap

/** Asks YouTube. Every function waits for the answer: never call them on the main thread. */
object YouTube {
    class Stream(val url: String, val loudness: Double, val loaded: Long)

    /** YouTube's streams last about six hours, and a song must also play to its end. */
    private const val StreamLife = 4 * 3600_000L

    /** After a robot check no song is asked for in this time: YouTube would refuse every one. */
    private const val BotCheckPause = 600_000L

    private val streams = ConcurrentHashMap<String, Stream>()
    private var visitor: String? = null
    private var botCheck: YouTubeException? = null
    private var botCheckTime = 0L

    fun page(request: Request): MusicPage = musicPageFromReply(send(request))

    fun knownStream(videoId: String): Stream? = streams[videoId]

    fun forget(videoId: String) {
        streams.remove(videoId)
    }

    @Synchronized
    fun stream(videoId: String): Stream {
        val now = System.currentTimeMillis()
        streams[videoId]?.let { if (now - it.loaded < StreamLife) return it }
        botCheck?.let { if (now - botCheckTime < BotCheckPause) throw it }
        val visitor = visitor ?: InnerTube.visitorFromReply(send(InnerTube.visitor())).also { visitor = it }
        val info = try {
            playerInfoFromReply(send(InnerTube.player(videoId, visitor)))
        } catch (error: YouTubeException) {
            if (error.isBotCheck) {
                botCheck = error
                botCheckTime = now
            }
            throw error
        }
        val master = read(open(info.playlistUrl))
        val sound = soundPlaylistUrl(master, info.playlistUrl, info.audioTrackId) ?: info.playlistUrl
        return Stream(sound, info.loudness, now).also { streams[videoId] = it }
    }

    private fun open(url: String): HttpURLConnection = (URL(url).openConnection() as HttpURLConnection).apply {
        connectTimeout = 20_000
        readTimeout = 20_000
        setRequestProperty("User-Agent", InnerTube.userAgent)
    }

    private fun send(request: Request): String = read(open(request.url).apply {
        request.headers.forEach(::setRequestProperty)
        doOutput = true
        outputStream.use { it.write(request.body.toByteArray()) }
    })

    private fun read(connection: HttpURLConnection): String = try {
        if (connection.responseCode != 200) throw IOException("${connection.url.host} answered HTTP ${connection.responseCode}")
        connection.inputStream.use { it.readBytes().decodeToString() }
    } finally {
        connection.disconnect()
    }
}
