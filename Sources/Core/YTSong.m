#import "YTSong.h"

#import "YTJSON.h"

@implementation YTSong
@synthesize videoID = _videoID;
@synthesize title = _title;
@synthesize artist = _artist;
@end

static NSString *ColumnText(NSDictionary *item, NSUInteger index) {
    NSArray *columns = YTValueAt(item, @"flexColumns", [NSArray class]);
    if (index >= [columns count]) return nil;
    return YTTextAt([columns objectAtIndex:index], @"musicResponsiveListItemFlexColumnRenderer.text");
}

static YTSong *SongFromItem(NSDictionary *item) {
    NSString *videoID = YTValueAt(item, @"playlistItemData.videoId", [NSString class]);
    NSString *title = ColumnText(item, 0);
    if ([videoID length] == 0 || [title length] == 0) return nil;
    YTSong *song = [[YTSong alloc] init];
    song.videoID = videoID;
    song.title = title;
    // "Artist • Album • 3:45"
    NSString *artist = [[ColumnText(item, 1) componentsSeparatedByString:@" \u2022 "] firstObject];
    song.artist = [artist length] ? artist : nil;
    return song;
}

/// YouTube moves its lists around, so this looks everywhere and follows no path.
static void Collect(id json, NSMutableArray *songs, NSMutableSet *seen) {
    if ([json isKindOfClass:[NSArray class]]) {
        for (id value in json) Collect(value, songs, seen);
    }
    if (![json isKindOfClass:[NSDictionary class]]) return;
    NSDictionary *item = YTValueAt(json, @"musicResponsiveListItemRenderer", [NSDictionary class]);
    YTSong *song = item ? SongFromItem(item) : nil;
    if (song && ![seen containsObject:song.videoID]) {
        [seen addObject:song.videoID];
        [songs addObject:song];
    }
    if (item) return;
    for (id key in json) Collect([json objectForKey:key], songs, seen);
}

NSArray *YTSongsFromReply(NSData *reply, NSError **error) {
    NSDictionary *json = YTJSONObject(reply, error);
    if (!json) return nil;
    NSMutableArray *songs = [NSMutableArray array];
    Collect(json, songs, [NSMutableSet set]);
    return songs;
}
