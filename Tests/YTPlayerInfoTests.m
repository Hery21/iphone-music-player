#import "YTPlayerInfo.h"
#import "YTTest.h"

static YTPlayerInfo *Info(NSString *json, NSString *expectedError) {
    NSError *error = nil;
    YTPlayerInfo *info = YTPlayerInfoFromReply([json dataUsingEncoding:NSUTF8StringEncoding], &error);
    YTAssert((info == nil) == (error != nil));
    YTAssertEqual([error localizedDescription], expectedError);
    return info;
}

static NSString *Reply(NSString *adaptiveFormats, NSString *more) {
    return [NSString stringWithFormat:@"{\"playabilityStatus\":{\"status\":\"OK\"},\"streamingData\":"
                                      @"{\"hlsManifestUrl\":\"https://m.test/master.m3u8\",\"adaptiveFormats\":[%@]}%@}",
                                      adaptiveFormats, more];
}

static void ReadsThePlaylist(void) {
    YTPlayerInfo *info = Info(Reply(@"", @""), nil);
    YTAssertEqual([[info playlistURL] absoluteString], @"https://m.test/master.m3u8");
    YTAssertEqual([info audioTrackID], nil);
}

static NSString *Sound(NSString *track, BOOL isDefault, NSString *xtags) {
    return [NSString stringWithFormat:@"{\"itag\":140,\"xtags\":\"%@\",\"audioTrack\":{\"id\":\"%@\",\"audioIsDefault\":%@}}",
                                      xtags, track, isDefault ? @"true" : @"false"];
}

static void PrefersTheOriginalSoundOverTheDefault(void) {
    // "acont" = "original" and "dubbed" as YouTube packs them: a protobuf in URL-safe Base64.
    NSString *original = @"ChEKBWFjb250EghvcmlnaW5hbA", *dubbed = @"Cg8KBWFjb250EgZkdWJiZWQ=";
    NSString *formats = [@[ Sound(@"en.3", YES, dubbed), Sound(@"ja.4", NO, original) ] componentsJoinedByString:@","];
    YTAssertEqual([Info(Reply(formats, @""), nil) audioTrackID], @"ja.4");
}

static void FallsBackToTheDefaultSound(void) {
    NSString *formats = [@[ Sound(@"de.3", NO, @"?"), Sound(@"en.4", YES, @"") ] componentsJoinedByString:@","];
    YTAssertEqual([Info(Reply(formats, @""), nil) audioTrackID], @"en.4");
}

static void ReportsWhyASongCannotPlay(void) {
    Info(@"{\"playabilityStatus\":{\"status\":\"LOGIN_REQUIRED\",\"reason\":\"Sign in to confirm you're not a bot\"}}",
         @"LOGIN_REQUIRED: Sign in to confirm you're not a bot");
    Info(@"{\"playabilityStatus\":{\"status\":\"ERROR\"}}", @"ERROR: no reason given");
    Info(@"{\"playabilityStatus\":{\"status\":\"OK\"}}", @"YouTube sent no HLS playlist");
    Info(@"{\"playabilityStatus\":{\"status\":\"OK\"},\"streamingData\":{\"hlsManifestUrl\":5}}", @"YouTube sent no HLS playlist");
    Info(@"<html></html>", @"YouTube sent an unexpected reply");
    Info(@"{}", @"Unknown status: no reason given");
}

static void ReadsTheLoudness(void) {
    NSString *formats = @"{\"itag\":251,\"loudnessDb\":9},{\"itag\":140,\"loudnessDb\":6.5,\"bitrate\":131000,\"averageBitrate\":129478}";
    YTAssert([Info(Reply(formats, @""), nil) loudness] == 6.5);
    YTAssert([Info(Reply(formats, @""), nil) bitsPerSecond] == 129478);
    YTAssert([Info(Reply(@"", @""), nil) loudness] == 0);
    YTAssert(YTVolumeForLoudness(-5) == 1);
    YTAssert(YTVolumeForLoudness(20) > 0.099 && YTVolumeForLoudness(20) < 0.101);
}

static NSString *Media(NSString *group, NSString *track, NSString *address) {
    return [NSString stringWithFormat:@"#EXT-X-MEDIA:URI=\"%@\",TYPE=AUDIO,GROUP-ID=\"%@\",NAME=\"Default, or not\","
                                      @"YT-EXT-AUDIO-CONTENT-ID=\"%@\"\n",
                                      address, group, track];
}

static NSString *Sounds(NSString *lines, NSString *track) {
    NSString *master = [NSString stringWithFormat:@"#EXTM3U\r\n%@#EXT-X-STREAM-INF:CODECS=\"avc1.4d401f,mp4a.40.2\",AUDIO=\"234\"\n"
                                                  @"https://m.test/video.m3u8\n",
                                                  lines];
    return [YTSoundPlaylistURL(master, [NSURL URLWithString:@"https://m.test/a/master.m3u8"], track) absoluteString];
}

static void FindsTheSoundPlaylist(void) {
    NSString *low = Media(@"233", @"en.4", @"https://m.test/low"), *high = Media(@"234", @"en.4", @"https://m.test/high,1");
    NSString *dub = Media(@"234", @"de.3", @"https://m.test/dub");
    YTAssertEqual(Sounds([low stringByAppendingString:high], nil), @"https://m.test/high,1");
    YTAssertEqual(Sounds([dub stringByAppendingString:high], @"en.4"), @"https://m.test/high,1");
    YTAssertEqual(Sounds([dub stringByAppendingString:low], @"en.4"), @"https://m.test/low");
    YTAssertEqual(Sounds(Media(@"234", @"", @"sound.m3u8"), nil), @"https://m.test/a/sound.m3u8");
    YTAssertEqual(Sounds(@"#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"234\"\n#EXT-X-MEDIA:TYPE=SUBTITLES,URI=\"s\"\n", nil), nil);
}

static void TellsBotChecksFromSongsForAdults(void) {
    NSString *form = @"{\"playabilityStatus\":{\"status\":\"%@\",\"reason\":\"%@\"}}";
    NSError *error = nil;
    YTPlayerInfoFromReply([[NSString stringWithFormat:form, @"LOGIN_REQUIRED", @"Sign in to confirm you\u2019re not a bot"] dataUsingEncoding:NSUTF8StringEncoding], &error);
    YTAssert(YTIsBotCheck(error));
    YTPlayerInfoFromReply([[NSString stringWithFormat:form, @"LOGIN_REQUIRED", @"Sign in to confirm your age"] dataUsingEncoding:NSUTF8StringEncoding], &error);
    YTAssert(error && !YTIsBotCheck(error));
    YTPlayerInfoFromReply([[NSString stringWithFormat:form, @"UNPLAYABLE", @"Not a bot"] dataUsingEncoding:NSUTF8StringEncoding], &error);
    YTAssert(error && !YTIsBotCheck(error));
    YTAssert(!YTIsBotCheck(nil));
}

void YTRunPlayerInfoTests(void) {
    TellsBotChecksFromSongsForAdults();
    ReadsTheLoudness();
    FindsTheSoundPlaylist();
    ReadsThePlaylist();
    PrefersTheOriginalSoundOverTheDefault();
    FallsBackToTheDefaultSound();
    ReportsWhyASongCannotPlay();
}
