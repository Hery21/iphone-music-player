#import "YTSong.h"
#import "YTTest.h"

static NSString *Item(NSString *videoID, NSString *title, NSString *byline) {
    NSString *column = @"{\"musicResponsiveListItemFlexColumnRenderer\":{\"text\":{\"runs\":[%@]}}}";
    return [NSString stringWithFormat:@"{\"musicResponsiveListItemRenderer\":{\"playlistItemData\":{\"videoId\":\"%@\"},"
                                      @"\"flexColumns\":[%@,%@]}}",
                                      videoID, [NSString stringWithFormat:column, title],
                                      [NSString stringWithFormat:column, byline]];
}

static NSArray *Songs(NSString *json) {
    return YTSongsFromReply([json dataUsingEncoding:NSUTF8StringEncoding], NULL);
}

static void ReadsTitleAndArtists(void) {
    NSString *byline = @"{\"text\":\"Ann\"},{\"text\":\" & \"},{\"text\":\"Bob\"},{\"text\":\" \u2022 \"},"
                       @"{\"text\":\"Album\"},{\"text\":\" \u2022 \"},{\"text\":\"3:45\"}";
    NSString *item = Item(@"abc", @"{\"text\":\"First\"}", byline);
    NSArray *songs = Songs([NSString stringWithFormat:@"{\"contents\":{\"tabs\":[{\"shelf\":[%@]}]}}", item]);
    YTAssert([songs count] == 1);
    YTAssertEqual([[songs firstObject] videoID], @"abc");
    YTAssertEqual([[songs firstObject] title], @"First");
    YTAssertEqual([[songs firstObject] artist], @"Ann & Bob");
}

static void KeepsOrderAndSkipsWhatIsNoSong(void) {
    NSString *json = [NSString stringWithFormat:@"{\"a\":[%@,%@,%@,%@,{\"musicResponsiveListItemRenderer\":{}},5,null]}",
                                                Item(@"1", @"{\"text\":\"One\"}", @""), Item(@"2", @"{\"text\":\"Two\"}", @""),
                                                Item(@"1", @"{\"text\":\"Again\"}", @""), Item(@"3", @"", @"")];
    NSArray *titles = @[ @"One", @"Two" ];
    YTAssertEqual([Songs(json) valueForKey:@"title"], titles);
    YTAssertEqual([[Songs(json) firstObject] artist], nil);
}

void YTRunSongTests(void) {
    ReadsTitleAndArtists();
    KeepsOrderAndSkipsWhatIsNoSong();
    YTAssertEqual(Songs(@"{}"), @[]);
    YTAssertEqual(Songs(@"<html>"), nil);
}
