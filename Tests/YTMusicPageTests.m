#import "PLSong.h"
#import "YTMusicPage.h"
#import "YTTest.h"

static YTMusicPage *Page(NSString *json) {
    return YTMusicPageFromReply([json dataUsingEncoding:NSUTF8StringEncoding], NULL);
}

static NSString *Run(NSString *text, NSString *browseID) {
    if (!browseID) return [NSString stringWithFormat:@"{\"text\":\"%@\"}", text];
    return [NSString stringWithFormat:@"{\"text\":\"%@\",\"navigationEndpoint\":{\"browseEndpoint\":{\"browseId\":\"%@\"}}}", text, browseID];
}

static NSString *Column(NSString *runs) {
    return [NSString stringWithFormat:@"{\"musicResponsiveListItemFlexColumnRenderer\":{\"text\":{\"runs\":[%@]}}}", runs];
}

static NSString *Item(NSString *columns, NSString *more) {
    return [NSString stringWithFormat:@"{\"musicResponsiveListItemRenderer\":{\"flexColumns\":[%@]%@}}", columns, more];
}

static NSString *Video(NSString *videoID) {
    return [NSString stringWithFormat:@",\"playlistItemData\":{\"videoId\":\"%@\"}", videoID];
}

static void ReadsASong(void) {
    NSString *line = [@[ Run(@"Ann", @"UC1"), Run(@" & ", nil), Run(@"Bob", @"UC2"), Run(@" \u2022 ", nil), Run(@"Album", @"MPREb_1"),
                         Run(@" \u2022 ", nil), Run(@"3:45", nil) ] componentsJoinedByString:@","];
    NSString *images = @",\"thumbnail\":{\"musicThumbnailRenderer\":{\"thumbnail\":{\"thumbnails\":[{\"url\":\"s\",\"width\":60},"
                       @"{\"url\":\"l\",\"width\":544},{\"url\":\"xl\",\"width\":1200}]}}}";
    NSString *columns = [@[ Column(Run(@"First", nil)), Column(line) ] componentsJoinedByString:@","];
    YTMusicPage *page = Page([NSString stringWithFormat:@"{\"a\":{\"b\":[%@]}}", Item(columns, [Video(@"abc") stringByAppendingString:images])]);
    YTAssert([page.songs count] == 1);
    PLSong *song = [page.songs firstObject];
    YTAssertEqual([song videoID], @"abc");
    YTAssertEqual(song.title, @"First");
    YTAssertEqual(song.artist, @"Ann & Bob");
    YTAssertEqual(song.artistID, @"UC1");
    YTAssertEqual(song.album, @"Album");
    YTAssertEqual(song.albumID, @"MPREb_1");
    YTAssertEqual(song.imageURL, @"l");
    YTAssert(song.duration == 225);
    YTAssertEqual(page.title, nil);
}

static void ReadsASongInAnAlbumOrPlaylist(void) {
    NSString *length = @",\"fixedColumns\":[{\"musicResponsiveListItemFixedColumnRenderer\":{\"text\":{\"runs\":[{\"text\":\"3:58\"}]}}}]";
    NSString *columns = [@[ Column(Run(@"One", nil)), Column(@""), Column(Run(@"Album", @"MPREb_1")) ] componentsJoinedByString:@","];
    PLSong *song = [Page(Item(columns, [Video(@"1") stringByAppendingString:length])).songs firstObject];
    YTAssertEqual(song.artist, nil);
    YTAssertEqual(song.album, @"Album");
    YTAssert(song.duration == 238);
}

static void ReadsCards(void) {
    NSString *link = @",\"navigationEndpoint\":{\"browseEndpoint\":{\"browseId\":\"UC1\"}}";
    NSString *row = Item([@[ Column(Run(@"Ann", nil)), Column(Run(@"Artist", nil)) ] componentsJoinedByString:@","], link);
    NSString *tile = @"{\"musicTwoRowItemRenderer\":{\"title\":{\"runs\":[{\"text\":\"Album\"}]},\"subtitle\":{\"runs\":[{\"text\":\"2021\"}]},"
                     @"\"navigationEndpoint\":{\"browseEndpoint\":{\"browseId\":\"MPREb_1\"}}}}";
    NSString *noPage = @"{\"musicTwoRowItemRenderer\":{\"title\":{\"runs\":[{\"text\":\"Video\"}]}}}";
    YTMusicPage *page = Page([NSString stringWithFormat:@"{\"a\":[%@,%@,%@,%@]}", row, tile, tile, noPage]);
    NSArray *titles = @[ @"Ann", @"Album" ];
    YTAssertEqual([page.cards valueForKey:@"title"], titles);
    YTAssert([[page.cards firstObject] isArtist]);
    YTAssertEqual([[page.cards lastObject] subtitle], @"2021");
    YTAssertEqual(page.songs, @[]);
}

static void ReadsARadio(void) {
    NSString *item = [NSString stringWithFormat:@"{\"playlistPanelVideoRenderer\":{\"videoId\":\"q\",\"title\":{\"runs\":[{\"text\":\"T\"}]},"
                                                @"\"lengthText\":{\"runs\":[{\"text\":\"1:57\"}]},\"longBylineText\":{\"runs\":[%@,%@,%@]}}}",
                                                Run(@"Ann", @"UC1"), Run(@" \u2022 ", nil), Run(@"1985", nil)];
    YTMusicPage *page = Page([NSString stringWithFormat:@"{\"playlistPanelRenderer\":{\"contents\":[%@],\"continuations\":"
                                                        @"[{\"nextRadioContinuationData\":{\"continuation\":\"more\"}}]}}", item]);
    PLSong *song = [page.songs firstObject];
    YTAssertEqual(song.artist, @"Ann");
    YTAssert(song.duration == 117);
    YTAssertEqual(page.continuation, @"more");
}

static void ReadsTheHeader(void) {
    YTMusicPage *page = Page(@"{\"musicResponsiveHeaderRenderer\":{\"title\":{\"runs\":[{\"text\":\"Album\"}]},"
                             @"\"subtitle\":{\"runs\":[{\"text\":\"2007\"}]},\"straplineTextOne\":{\"runs\":[{\"text\":\"Ann\"}]}}}");
    YTAssertEqual(page.title, @"Album");
    YTAssertEqual(page.subtitle, @"Ann");
    page = Page(@"{\"musicResponsiveHeaderRenderer\":{\"title\":{\"runs\":[{\"text\":\"List\"}]},\"facepile\":{\"avatarStackViewModel\":"
                @"{\"text\":{\"content\":\"Bob\"}}}}}");
    YTAssertEqual(page.subtitle, @"Bob");
}

static void FillsInAnAlbumsSongs(void) {
    NSString *item = Item([@[ Column(Run(@"One", nil)), Column(@"") ] componentsJoinedByString:@","], Video(@"1"));
    PLSong *song = [Page([NSString stringWithFormat:@"{\"a\":[%@],\"musicResponsiveHeaderRenderer\":{\"title\":{\"runs\":[{\"text\":\"Album\"}]},"
                                                    @"\"straplineTextOne\":{\"runs\":[{\"text\":\"Ann\"}]}}}", item]).songs firstObject];
    YTAssertEqual(song.album, @"Album");
    YTAssertEqual(song.artist, @"Ann");
}

static void ContinuesOnlyRealLists(void) {
    NSString *next = @"\"continuations\":[{\"nextContinuationData\":{\"continuation\":\"%@\"}}]";
    NSString *shelf = [NSString stringWithFormat:next, @"songs"], *others = [NSString stringWithFormat:next, @"sections"];
    YTAssertEqual(Page([NSString stringWithFormat:@"{\"sectionListRenderer\":{%@}}", others]).continuation, nil);
    YTAssertEqual(Page([NSString stringWithFormat:@"{\"sectionListRenderer\":{\"contents\":[{\"musicPlaylistShelfRenderer\":{%@}}],%@}}", shelf, others])
                      .continuation, @"songs");
    YTAssertEqual(Page(@"{\"x\":[{\"continuationItemRenderer\":{\"continuationEndpoint\":{\"continuationCommand\":{\"token\":\"t\"}}}}]}").continuation, @"t");
}

static void SurvivesNonsense(void) {
    YTAssertEqual(Page(@"<html>"), nil);
    YTMusicPage *page = Page(@"{\"musicResponsiveListItemRenderer\":5,\"a\":[{\"musicTwoRowItemRenderer\":[]},{\"playlistPanelVideoRenderer\":null},"
                             @"{\"musicResponsiveListItemRenderer\":{\"flexColumns\":[7]}}]}");
    YTAssertEqual(page.songs, @[]);
    YTAssertEqual(page.cards, @[]);
}

static NSString *Target(NSString *link) {
    NSDictionary *target = YTTargetOfLink(link);
    return [[target allValues] firstObject];
}

static void UnderstandsLinks(void) {
    YTAssertEqual(YTTargetOfLink(@"https://music.youtube.com/watch?v=an9Ci_Usny0&list=RD1"), @{ @"videoID" : @"an9Ci_Usny0" });
    YTAssertEqual(YTTargetOfLink(@" youtube.com/playlist?list=PL-1_a&si=x "), @{ @"browseID" : @"VLPL-1_a" });
    YTAssertEqual(Target(@"https://youtu.be/an9Ci_Usny0?si=abc"), @"an9Ci_Usny0");
    YTAssertEqual(Target(@"https://www.youtube.com/shorts/an9Ci_Usny0"), @"an9Ci_Usny0");
    YTAssertEqual(Target(@"https://music.youtube.com/browse/MPREb_2t8"), @"MPREb_2t8");
    YTAssertEqual(Target(@"https://music.youtube.com/channel/UC12"), @"UC12");
    YTAssertEqual(Target(@"https://example.com/watch?v=an9Ci_Usny0"), nil);
    YTAssertEqual(Target(@"https://notyoutube.com/watch?v=an9Ci_Usny0"), nil);
    YTAssertEqual(Target(@"radiohead"), nil);
    YTAssertEqual(Target(nil), nil);
}

void YTRunMusicPageTests(void) {
    ReadsASong();
    ReadsASongInAnAlbumOrPlaylist();
    ReadsCards();
    ReadsARadio();
    ReadsTheHeader();
    FillsInAnAlbumsSongs();
    ContinuesOnlyRealLists();
    SurvivesNonsense();
    UnderstandsLinks();
}
