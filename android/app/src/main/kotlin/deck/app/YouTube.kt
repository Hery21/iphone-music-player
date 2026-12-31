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
    class Stream(val url: String, val isSoundOnly: Boolean, val loudness: Double, val bitsPerSecond: Double, val loaded: Long)

    /** YouTube's streams last about six hours, and a song must also play to its end. */
    private const val StreamLife = 4 * 3600_000L

    /** After a robot check no song is asked for in this time: YouTube would refuse every one. */
    private const val BotCheckPause = 600_000L

    private val streams = ConcurrentHashMap<String, Stream>()
    private var visitor: String? = null
    private var botCheck: YouTubeException? = null
    private var botCheckTime = 0L

    /** Only for tests in an emulator: a server that stands for YouTube, which refuses such machines. Empty in every app that is given to people. */
    private val stand = BuildConfig.STAND_IN

    fun page(request: Request): MusicPage = musicPageFromReply(if (stand.isEmpty()) send(request) else read(open("$stand/page.json")).decodeToString())

    /** Any file, such as a piece of a song. */
    fun fetch(url: String): ByteArray = read(open(url))

    /** Whether YouTube took the app for a robot a short while ago. */
    val isRefusing get() = botCheck != null && System.currentTimeMillis() - botCheckTime < BotCheckPause

    fun knownStream(videoId: String): Stream? = streams[videoId]

    fun forget(videoId: String) {
        streams.remove(videoId)
    }

    @Synchronized
    fun stream(videoId: String): Stream {
        val now = System.currentTimeMillis()
        streams[videoId]?.let { if (now - it.loaded < StreamLife) return it }
        botCheck?.let { if (isRefusing) throw it }
        if (stand.isNotEmpty()) return Stream("$stand/sound.m3u8", true, 0.0, 129478.0, now).also { streams[videoId] = it }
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
        val master = read(open(info.playlistUrl)).decodeToString()
        val sound = soundPlaylistUrl(master, info.playlistUrl, info.audioTrackId)
        return Stream(sound ?: info.playlistUrl, sound != null, info.loudness, info.bitsPerSecond, now).also { streams[videoId] = it }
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
    }).decodeToString()

    private fun read(connection: HttpURLConnection): ByteArray = try {
        if (connection.responseCode != 200) throw IOException("${connection.url.host} answered HTTP ${connection.responseCode}")
        connection.inputStream.use { it.readBytes() }
    } finally {
        connection.disconnect()
    }
}
