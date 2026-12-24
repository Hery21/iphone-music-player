#import "PLLyrics.h"
#import "YTTest.h"

static NSString *Texts(NSArray *lines) {
    return [[lines valueForKey:@"text"] componentsJoinedByString:@"|"];
}

static void ReadsTimedLyrics(void) {
    NSArray *lines = PLLyricsFromText(@"[ar:Ann]\r\n[00:12.50]First\r\n[01:02.00] Second \n[00:30.0]\n[00:05][00:40.00]Again\nnoise");
    YTAssertEqual(Texts(lines), @"Again|First||Again|Second");
    YTAssert([(PLLyricLine *)[lines objectAtIndex:1] time] == 12.5);
    YTAssert([(PLLyricLine *)[lines lastObject] time] == 62);
}

static void FindsTheLineBeingSung(void) {
    NSArray *lines = PLLyricsFromText(@"[00:10.00]a\n[00:20.00]b\n");
    YTAssert(PLLyricLineAt(lines, 9.9) == NSNotFound);
    YTAssert(PLLyricLineAt(lines, 10) == 0);
    YTAssert(PLLyricLineAt(lines, 19.9) == 0);
    YTAssert(PLLyricLineAt(lines, 500) == 1);
    YTAssert(PLLyricLineAt(PLLyricsFromText(@"a\nb"), 5) == NSNotFound);
    YTAssert(PLLyricLineAt(nil, 5) == NSNotFound);
}

static void HeedsTheOffset(void) {
    NSArray *lines = PLLyricsFromText(@"[offset:+500]\n[00:00.20]a\n[00:10.00]b");
    YTAssert([(PLLyricLine *)[lines objectAtIndex:0] time] == 0);
    YTAssert([(PLLyricLine *)[lines objectAtIndex:1] time] == 9.5);
}

static void ReadsPlainLyrics(void) {
    YTAssertEqual(Texts(PLLyricsFromText(@"\n[Chorus]\nLa la\n\nLa\n\n")), @"[Chorus]|La la||La");
    YTAssertEqual(PLLyricsFromText(@""), @[]);
    YTAssertEqual(PLLyricsFromText(nil), @[]);
}

static void AsksLRCLib(void) {
    NSString *url = [[PLLyricsRequest(@"Rock & Roll (feat. Bob) [Live]", @"Zo\u00eb & Ann") URL] absoluteString];
    YTAssertEqual(url, @"https://lrclib.net/api/search?track_name=Rock%20%26%20Roll&artist_name=Zo%C3%AB");
    YTAssertEqual([[PLLyricsRequest(@"(Intro)", nil) URL] absoluteString], @"https://lrclib.net/api/search?track_name=%28Intro%29");
}

static NSString *Reply(NSString *json, double duration) {
    return PLLyricsTextFromReply([json dataUsingEncoding:NSUTF8StringEncoding], duration);
}

static void ChoosesTheBestLyrics(void) {
    NSString *results = @"[{\"duration\":200,\"syncedLyrics\":\"live\"},{\"duration\":180.4,\"syncedLyrics\":null,\"plainLyrics\":\"plain\"},"
                        @"{\"duration\":182,\"syncedLyrics\":\"near\"},{\"duration\":181,\"syncedLyrics\":\"nearest\"},5]";
    YTAssertEqual(Reply(results, 180), @"nearest");
    YTAssertEqual(Reply(results, 177), @"plain");
    YTAssertEqual(Reply(results, 100), nil);
    YTAssertEqual(Reply(results, 0), @"live");
    YTAssertEqual(Reply(@"[]", 0), nil);
    YTAssertEqual(Reply(@"{\"code\":404}", 0), nil);
    YTAssertEqual(Reply(@"oops", 0), nil);
}

void YTRunLyricsTests(void) {
    ReadsTimedLyrics();
    FindsTheLineBeingSung();
    HeedsTheOffset();
    ReadsPlainLyrics();
    AsksLRCLib();
    ChoosesTheBestLyrics();
}
