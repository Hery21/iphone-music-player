package deck.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class YouTubeTest {
    private fun body(request: Request) = jsonOrNull(request.body)

    @Test fun `player requests identify as visionOS`() {
        val visitor = InnerTube.visitor()
        assertEquals("https://youtubei.googleapis.com/youtubei/v1/visitor_id?prettyPrint=false", visitor.url)
        assertEquals("101", visitor.headers["X-YouTube-Client-Name"])
        assertEquals("1.02", visitor.headers["X-YouTube-Client-Version"])
        assertEquals("VISIONOS", body(visitor).text("context.client.clientName"))
        assertNull(body(visitor).at("context.client.visitorData"))
        val player = InnerTube.player("aqz-KE-bpKQ", "visitor%3D")
        assertEquals("visitor%3D", player.headers["X-Goog-Visitor-Id"])
        assertEquals("visitor%3D", body(player).text("context.client.visitorData"))
        assertEquals("aqz-KE-bpKQ", body(player).text("videoId"))
        assertTrue(body(player).isTrue("contentCheckOk") && body(player).isTrue("racyCheckOk"))
    }

    @Test fun `asks for pages of YouTube Music`() {
        val search = InnerTube.search("big \"buck\" bunny", SearchFilter.Playlists)
        assertEquals("67", search.headers["X-YouTube-Client-Name"])
        assertEquals("WEB_REMIX", body(search).text("context.client.clientName"))
        assertEquals("big \"buck\" bunny", body(search).text("query"))
        assertEquals("EgWKAQIoAQ==", body(search).text("params"))
        assertEquals("RDAMVMabc", body(InnerTube.radio("abc")).text("playlistId"))
        val more = InnerTube.more(InnerTube.radio("abc"), "token")
        assertEquals("https://youtubei.googleapis.com/youtubei/v1/next?prettyPrint=false", more.url)
        assertEquals("token", body(more).text("continuation"))
        assertNull(body(more).text("videoId"))
    }

    @Test fun `reads the visitor ID`() {
        assertEquals("v", InnerTube.visitorFromReply("""{"responseContext":{"visitorData":"v"}}"""))
        assertEquals("YouTube sent no visitor ID", assertFailsWith<YouTubeException> { InnerTube.visitorFromReply("{}") }.message)
    }

    // The player

    private fun reply(formats: String) =
        """{"playabilityStatus":{"status":"OK"},"streamingData":{"hlsManifestUrl":"https://m.test/master.m3u8","adaptiveFormats":[$formats]}}"""

    private fun sound(track: String, isDefault: Boolean, xtags: String) =
        """{"itag":140,"xtags":"$xtags","audioTrack":{"id":"$track","audioIsDefault":$isDefault}}"""

    @Test fun `reads how to play a song`() {
        val info = playerInfoFromReply(reply("""{"itag":251,"loudnessDb":9},{"itag":140,"loudnessDb":6.5,"bitrate":131000,"averageBitrate":129478}"""))
        assertEquals("https://m.test/master.m3u8", info.playlistUrl)
        assertEquals(6.5, info.loudness)
        assertEquals(129478.0, info.bitsPerSecond)
        assertEquals(0.0, playerInfoFromReply(reply("")).loudness)
        assertEquals(1.0, volumeForLoudness(-5.0))
        assertEquals(0.1, volumeForLoudness(30.0), 0.001)
    }

    @Test fun `prefers the original sound`() {
        // "acont" = "original" and "dubbed" as YouTube packs them.
        val original = "ChEKBWFjb250EghvcmlnaW5hbA"
        val dubbed = "Cg8KBWFjb250EgZkdWJiZWQ="
        assertEquals("ja.4", playerInfoFromReply(reply(sound("en.3", true, dubbed) + "," + sound("ja.4", false, original))).audioTrackId)
        assertEquals("en.4", playerInfoFromReply(reply(sound("de.3", false, "?") + "," + sound("en.4", true, ""))).audioTrackId)
    }

    @Test fun `says why a song cannot play`() {
        fun failure(reply: String) = assertFailsWith<YouTubeException> { playerInfoFromReply(reply) }
        fun refusal(status: String, reason: String) = failure("""{"playabilityStatus":{"status":"$status","reason":"$reason"}}""")
        val bot = refusal("LOGIN_REQUIRED", "Sign in to confirm you\u2019re not a bot")
        assertEquals("LOGIN_REQUIRED: Sign in to confirm you\u2019re not a bot", bot.message)
        assertTrue(bot.isBotCheck)
        assertFalse(refusal("LOGIN_REQUIRED", "Sign in to confirm your age").isBotCheck)
        assertFalse(refusal("UNPLAYABLE", "Not a bot").isBotCheck)
        assertEquals("YouTube sent no HLS playlist", failure("""{"playabilityStatus":{"status":"OK"},"streamingData":{"hlsManifestUrl":5}}""").message)
        assertEquals("YouTube sent an unexpected reply", failure("<html></html>").message)
        assertEquals("Unknown status: no reason given", failure("{}").message)
    }

    private fun media(group: String, track: String, address: String) =
        """#EXT-X-MEDIA:URI="$address",TYPE=AUDIO,GROUP-ID="$group",NAME="Default, or not",YT-EXT-AUDIO-CONTENT-ID="$track"""" + "\n"

    private fun sounds(lines: String, track: String?) = soundPlaylistUrl(
        "#EXTM3U\r\n$lines#EXT-X-STREAM-INF:CODECS=\"avc1.4d401f,mp4a.40.2\",AUDIO=\"234\"\nhttps://m.test/video.m3u8\n", "https://m.test/a/master.m3u8", track)

    @Test fun `finds the sound playlist`() {
        val low = media("233", "en.4", "https://m.test/low")
        val high = media("234", "en.4", "https://m.test/high,1")
        val dub = media("234", "de.3", "https://m.test/dub")
        assertEquals("https://m.test/high,1", sounds(low + high, null))
        assertEquals("https://m.test/high,1", sounds(dub + high, "en.4"))
        assertEquals("https://m.test/low", sounds(dub + low, "en.4"))
        assertEquals("https://m.test/a/sound.m3u8", sounds(media("234", "", "sound.m3u8"), null))
        assertNull(sounds("#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"234\"\n#EXT-X-MEDIA:TYPE=SUBTITLES,URI=\"s\"\n", null))
    }

    // Pages

    private fun run(text: String, browseId: String? = null) = if (browseId == null) """{"text":"$text"}"""
        else """{"text":"$text","navigationEndpoint":{"browseEndpoint":{"browseId":"$browseId"}}}"""

    private fun column(vararg runs: String) = """{"musicResponsiveListItemFlexColumnRenderer":{"text":{"runs":[${runs.joinToString(",")}]}}}"""
    private fun item(columns: List<String>, more: String) = """{"musicResponsiveListItemRenderer":{"flexColumns":[${columns.joinToString(",")}],$more}}"""
    private fun video(id: String) = """"playlistItemData":{"videoId":"$id"}"""

    @Test fun `reads a song`() {
        val line = column(run("Ann", "UC1"), run(" & "), run("Bob", "UC2"), run(" \u2022 "), run("Album", "MPREb_1"), run(" \u2022 "), run("3:45"))
        val images = """"thumbnail":{"musicThumbnailRenderer":{"thumbnail":{"thumbnails":[{"url":"s","width":60},{"url":"l","width":544},{"url":"xl","width":1200}]}}}"""
        val page = musicPageFromReply("""{"a":{"b":[${item(listOf(column(run("First")), line), video("abc") + "," + images)}]}}""")
        val song = page.songs.single()
        assertEquals(listOf("abc", "First", "Ann & Bob", "UC1", "Album", "MPREb_1", "l"),
            listOf(song.videoId, song.title, song.artist, song.artistId, song.album, song.albumId, song.imageUrl))
        assertEquals(225.0, song.duration)
        assertNull(page.title)
    }

    @Test fun `reads a song in a playlist`() {
        val length = """"fixedColumns":[{"musicResponsiveListItemFixedColumnRenderer":{"text":{"runs":[{"text":"3:58"}]}}}]"""
        val song = musicPageFromReply(item(listOf(column(run("One")), column(), column(run("Album", "MPREb_1"))), video("1") + "," + length)).songs.single()
        assertNull(song.artist)
        assertEquals("Album", song.album)
        assertEquals(238.0, song.duration)
    }

    @Test fun `reads cards`() {
        val row = item(listOf(column(run("Ann")), column(run("Artist"))), """"navigationEndpoint":{"browseEndpoint":{"browseId":"UC1"}}""")
        val tile = """{"musicTwoRowItemRenderer":{"title":{"runs":[{"text":"Album"}]},"subtitle":{"runs":[{"text":"2021"}]},
            "navigationEndpoint":{"browseEndpoint":{"browseId":"MPREb_1"}}}}"""
        val page = musicPageFromReply("""{"a":[$row,$tile,$tile,{"musicTwoRowItemRenderer":{"title":{"runs":[{"text":"Video"}]}}}]}""")
        assertEquals(listOf("Ann", "Album"), page.cards.map { it.title })
        assertTrue(page.cards.first().isArtist)
        assertEquals("2021", page.cards.last().subtitle)
    }

    @Test fun `reads a radio`() {
        val item = """{"playlistPanelVideoRenderer":{"videoId":"q","title":{"runs":[{"text":"T"}]},"lengthText":{"runs":[{"text":"1:57"}]},
            "longBylineText":{"runs":[${run("Ann", "UC1")},${run(" \u2022 ")},${run("1985")}]}}}"""
        val page = musicPageFromReply("""{"playlistPanelRenderer":{"contents":[$item],"continuations":[{"nextRadioContinuationData":{"continuation":"more"}}]}}""")
        assertEquals("Ann" to 117.0, page.songs.single().let { it.artist to it.duration })
        assertEquals("more", page.continuation)
    }

    @Test fun `an album's header fills in its songs`() {
        val header = """"musicResponsiveHeaderRenderer":{"title":{"runs":[{"text":"Album"}]},"subtitle":{"runs":[{"text":"2007"}]},"straplineTextOne":{"runs":[{"text":"Ann"}]}}"""
        val page = musicPageFromReply("""{"a":[${item(listOf(column(run("One")), column()), video("1"))}],$header}""")
        assertEquals("Album" to "Ann", page.title to page.subtitle)
        assertEquals("Album" to "Ann", page.songs.single().let { it.album to it.artist })
        val list = musicPageFromReply("""{"musicResponsiveHeaderRenderer":{"title":{"runs":[{"text":"List"}]},"facepile":{"avatarStackViewModel":{"text":{"content":"Bob"}}}}}""")
        assertEquals("Bob", list.subtitle)
    }

    @Test fun `continues only real lists`() {
        fun next(token: String) = """"continuations":[{"nextContinuationData":{"continuation":"$token"}}]"""
        assertNull(musicPageFromReply("""{"sectionListRenderer":{${next("sections")}}}""").continuation)
        assertEquals("songs", musicPageFromReply(
            """{"sectionListRenderer":{"contents":[{"musicPlaylistShelfRenderer":{${next("songs")}}}],${next("sections")}}}""").continuation)
        assertEquals("t", musicPageFromReply(
            """{"x":[{"continuationItemRenderer":{"continuationEndpoint":{"continuationCommand":{"token":"t"}}}}]}""").continuation)
    }

    @Test fun `survives nonsense`() {
        assertFailsWith<YouTubeException> { musicPageFromReply("<html>") }
        val page = musicPageFromReply("""{"musicResponsiveListItemRenderer":5,"a":[{"musicTwoRowItemRenderer":[]},{"playlistPanelVideoRenderer":null},
            {"musicResponsiveListItemRenderer":{"flexColumns":[7]}}]}""")
        assertEquals(0, page.songs.size + page.cards.size)
    }

    @Test fun `understands links`() {
        val video = LinkTarget.Video("an9Ci_Usny0")
        for (link in listOf("https://music.youtube.com/watch?v=an9Ci_Usny0&list=RD1", "https://youtu.be/an9Ci_Usny0?si=abc", "https://www.youtube.com/shorts/an9Ci_Usny0")) {
            assertEquals(video, targetOfLink(link))
        }
        assertEquals(LinkTarget.Page("VLPL-1_a"), targetOfLink(" youtube.com/playlist?list=PL-1_a&si=x "))
        assertEquals(LinkTarget.Page("MPREb_2t8"), targetOfLink("https://music.youtube.com/browse/MPREb_2t8"))
        assertEquals(LinkTarget.Page("UC12"), targetOfLink("https://music.youtube.com/channel/UC12"))
        for (link in listOf("https://example.com/watch?v=an9Ci_Usny0", "https://notyoutube.com/watch?v=an9Ci_Usny0", "radiohead", null)) assertNull(targetOfLink(link))
    }
}
