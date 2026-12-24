#import "YTMusicPage.h"

#import "PLSong.h"
#import "PLText.h"
#import "YTJSON.h"

@implementation YTCard
@synthesize browseID = _browseID;
@synthesize title = _title;
@synthesize subtitle = _subtitle;
@synthesize imageURL = _imageURL;

- (BOOL)isArtist {
    return [self.browseID hasPrefix:@"UC"];
}

- (NSDictionary *)dictionary {
    NSMutableDictionary *dictionary = [NSMutableDictionary dictionary];
    for (NSString *key in @[ @"browseID", @"title", @"subtitle", @"imageURL" ]) {
        if ([self valueForKey:key]) [dictionary setObject:[self valueForKey:key] forKey:key];
    }
    return dictionary;
}

+ (YTCard *)cardWithDictionary:(NSDictionary *)dictionary {
    YTCard *card = [[YTCard alloc] init];
    for (NSString *key in @[ @"browseID", @"title", @"subtitle", @"imageURL" ]) {
        [card setValue:YTValueAt(dictionary, key, [NSString class]) forKey:key];
    }
    return card.browseID && card.title ? card : nil;
}

@end

@implementation YTMusicPage
@synthesize title = _title;
@synthesize subtitle = _subtitle;
@synthesize imageURL = _imageURL;
@synthesize songs = _songs;
@synthesize cards = _cards;
@synthesize continuation = _continuation;
@end

static NSString *const Separator = @" \u2022 ";

/// The smallest picture that is large enough for the player, or else the largest.
static NSString *ImageURL(id json, NSString *path) {
    NSString *best = nil;
    double bestWidth = 0;
    for (id image in YTValueAt(json, path, [NSArray class])) {
        double width = [YTValueAt(image, @"width", [NSNumber class]) doubleValue];
        NSString *url = YTValueAt(image, @"url", [NSString class]);
        if (!url) continue;
        if (!best || (bestWidth < 300 ? width > bestWidth : width >= 300 && width < bestWidth)) {
            best = url;
            bestWidth = width;
        }
    }
    return best;
}

static NSString *BrowseID(id json) {
    return YTValueAt(json, @"navigationEndpoint.browseEndpoint.browseId", [NSString class]);
}

/// Fills in what a line such as "Artist & Artist • Album • 3:45" says.
static void ReadByline(PLSong *song, NSArray *runs) {
    NSMutableString *line = [NSMutableString string];
    for (id run in runs) {
        [line appendString:YTValueAt(run, @"text", [NSString class]) ?: @""];
        NSString *browseID = BrowseID(run);
        if ([browseID hasPrefix:@"MPRE"]) {
            song.albumID = browseID;
            song.album = YTValueAt(run, @"text", [NSString class]);
        } else if ([browseID hasPrefix:@"UC"] && !song.artistID) {
            song.artistID = browseID;
        }
    }
    NSArray *parts = [line componentsSeparatedByString:Separator];
    if ([[parts objectAtIndex:0] length]) song.artist = [parts objectAtIndex:0];
    if ([parts count] > 1) song.duration = PLSecondsFromText([parts lastObject]);
}

static NSDictionary *Column(NSDictionary *item, NSString *columns, NSString *renderer, NSUInteger index) {
    NSArray *all = YTValueAt(item, columns, [NSArray class]);
    return index < [all count] ? YTValueAt([all objectAtIndex:index], renderer, [NSDictionary class]) : nil;
}

static id FromListItem(NSDictionary *item) {
    NSString *renderer = @"musicResponsiveListItemFlexColumnRenderer";
    NSString *title = YTTextAt(Column(item, @"flexColumns", renderer, 0), @"text");
    NSDictionary *second = Column(item, @"flexColumns", renderer, 1);
    NSString *image = ImageURL(item, @"thumbnail.musicThumbnailRenderer.thumbnail.thumbnails");
    NSString *videoID = YTValueAt(item, @"playlistItemData.videoId", [NSString class]);
    if ([title length] == 0) return nil;
    if ([videoID length] == 0) {
        YTCard *card = [[YTCard alloc] init];
        card.browseID = BrowseID(item);
        card.title = title;
        card.subtitle = YTTextAt(second, @"text");
        card.imageURL = image;
        return card.browseID ? card : nil;
    }
    PLSong *song = PLSongMake(@"youtube", videoID, title, nil);
    song.imageURL = image;
    ReadByline(song, YTValueAt(second, @"text.runs", [NSArray class]));
    // Playlists have the album and the length in columns of their own.
    NSDictionary *third = Column(item, @"flexColumns", renderer, 2);
    for (id run in YTValueAt(third, @"text.runs", [NSArray class])) {
        if (![BrowseID(run) hasPrefix:@"MPRE"]) continue;
        song.albumID = BrowseID(run);
        song.album = YTValueAt(run, @"text", [NSString class]);
    }
    NSDictionary *fixed = Column(item, @"fixedColumns", @"musicResponsiveListItemFixedColumnRenderer", 0);
    if (fixed) song.duration = PLSecondsFromText(YTTextAt(fixed, @"text"));
    return song;
}

static YTCard *FromTile(NSDictionary *item) {
    YTCard *card = [[YTCard alloc] init];
    card.browseID = BrowseID(item);
    card.title = YTTextAt(item, @"title");
    card.subtitle = YTTextAt(item, @"subtitle");
    card.imageURL = ImageURL(item, @"thumbnailRenderer.musicThumbnailRenderer.thumbnail.thumbnails");
    return card.browseID && [card.title length] ? card : nil;
}

static PLSong *FromQueueItem(NSDictionary *item) {
    NSString *videoID = YTValueAt(item, @"videoId", [NSString class]), *title = YTTextAt(item, @"title");
    if ([videoID length] == 0 || [title length] == 0) return nil;
    PLSong *song = PLSongMake(@"youtube", videoID, title, nil);
    ReadByline(song, YTValueAt(item, @"longBylineText.runs", [NSArray class]));
    song.duration = PLSecondsFromText(YTTextAt(item, @"lengthText"));
    song.imageURL = ImageURL(item, @"thumbnail.thumbnails");
    return song;
}

static void ReadHeader(YTMusicPage *page, NSDictionary *header) {
    page.title = YTTextAt(header, @"title");
    // An album's artist, or who made the playlist.
    page.subtitle = YTTextAt(header, @"straplineTextOne")
                        ?: YTValueAt(header, @"facepile.avatarStackViewModel.text.content", [NSString class]) ?: YTTextAt(header, @"subtitle");
    page.imageURL = ImageURL(header, @"thumbnail.musicThumbnailRenderer.thumbnail.thumbnails");
}

/// What is found while going through a reply. Only lists that are pages of their own continue: not each row of an artist's page.
@interface YTCollector : NSObject {
  @public
    YTMusicPage *page;
    NSMutableArray *songs;
    NSMutableArray *cards;
    NSMutableSet *seen;
    BOOL isAlbum;
}
@end
@implementation YTCollector
@end

static BOOL AddOnce(NSMutableArray *list, id object, NSString *key, NSMutableSet *seen) {
    if (!object || [seen containsObject:key]) return NO;
    [seen addObject:key];
    [list addObject:object];
    return YES;
}

/// YouTube moves its lists around, so this looks everywhere and follows no path.
static void Collect(id json, YTCollector *found) {
    if ([json isKindOfClass:[NSArray class]]) {
        for (id value in json) Collect(value, found);
    }
    if (![json isKindOfClass:[NSDictionary class]]) return;
    for (NSString *key in json) {
        id value = [json objectForKey:key];
        if ([key isEqualToString:@"musicResponsiveListItemRenderer"]) {
            id item = FromListItem(value);
            if ([item isKindOfClass:[PLSong class]]) AddOnce(found->songs, item, [item songID], found->seen);
            if ([item isKindOfClass:[YTCard class]]) AddOnce(found->cards, item, [item browseID], found->seen);
        } else if ([key isEqualToString:@"musicTwoRowItemRenderer"]) {
            YTCard *card = FromTile(value);
            AddOnce(found->cards, card, card.browseID, found->seen);
        } else if ([key isEqualToString:@"playlistPanelVideoRenderer"]) {
            PLSong *song = FromQueueItem(value);
            AddOnce(found->songs, song, song.songID, found->seen);
        } else if ([key isEqualToString:@"musicResponsiveHeaderRenderer"] || [key isEqualToString:@"musicImmersiveHeaderRenderer"] ||
                   [key isEqualToString:@"musicVisualHeaderRenderer"]) {
            if (found->page.title) continue;
            ReadHeader(found->page, value);
            found->isAlbum = YTTextAt(value, @"straplineTextOne") != nil;
        } else if ([key isEqualToString:@"continuationItemRenderer"]) {
            NSString *token = YTValueAt(value, @"continuationEndpoint.continuationCommand.token", [NSString class]);
            if (token) found->page.continuation = token;
        } else {
            BOOL isList = [@[ @"musicShelfRenderer", @"musicPlaylistShelfRenderer", @"musicShelfContinuation",
                              @"musicPlaylistShelfContinuation", @"playlistPanelRenderer", @"playlistPanelContinuation" ] containsObject:key];
            NSArray *more = isList ? YTValueAt(value, @"continuations", [NSArray class]) : nil;
            NSString *token = [more count] ? YTValueAt([more objectAtIndex:0], @"nextContinuationData.continuation", [NSString class])
                                                  ?: YTValueAt([more objectAtIndex:0], @"nextRadioContinuationData.continuation", [NSString class])
                                           : nil;
            if (token) found->page.continuation = token;
            Collect(value, found);
        }
    }
}

YTMusicPage *YTMusicPageFromReply(NSData *reply, NSError **error) {
    NSDictionary *json = YTJSONObject(reply, error);
    if (!json) return nil;
    YTCollector *found = [[YTCollector alloc] init];
    YTMusicPage *page = [[YTMusicPage alloc] init];
    NSMutableArray *songs = [NSMutableArray array], *cards = [NSMutableArray array];
    found->page = page;
    found->songs = songs;
    found->cards = cards;
    found->seen = [NSMutableSet set];
    Collect(json, found);
    // An album's songs do not repeat what its header says.
    for (PLSong *song in found->isAlbum ? songs : nil) {
        song.artist = song.artist ?: page.subtitle;
        song.album = song.album ?: page.title;
        song.imageURL = song.imageURL ?: page.imageURL;
    }
    page.songs = songs;
    page.cards = cards;
    return page;
}

static NSString *QueryValue(NSString *link, NSString *name) {
    NSString *pattern = [NSString stringWithFormat:@"(?<=[?&]%@=)[A-Za-z0-9_-]+", name];
    NSRange range = [link rangeOfString:pattern options:NSRegularExpressionSearch];
    return range.location == NSNotFound ? nil : [link substringWithRange:range];
}

NSDictionary *YTTargetOfLink(NSString *link) {
    link = [link stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *site = @"^(https?://)?([a-z]+\\.)?(youtube\\.com|youtu\\.be)/";
    NSRange range = [link rangeOfString:site options:NSRegularExpressionSearch | NSCaseInsensitiveSearch];
    if (!link || range.location == NSNotFound) return nil;
    NSString *path = [link substringFromIndex:NSMaxRange(range)];

    NSString *video = QueryValue(link, @"v");
    if (!video) {
        NSString *host = [[link substringWithRange:range] lowercaseString];
        NSString *pattern = [host hasSuffix:@"youtu.be/"] ? @"^[A-Za-z0-9_-]{11}" : @"(?<=^shorts/|^embed/)[A-Za-z0-9_-]{11}";
        NSRange found = [path rangeOfString:pattern options:NSRegularExpressionSearch];
        if (found.location != NSNotFound) video = [path substringWithRange:found];
    }
    if ([video length] == 11) return @{ @"videoID" : video };
    NSString *list = QueryValue(link, @"list");
    if (list) return @{ @"browseID" : [@"VL" stringByAppendingString:list] };
    NSRange browse = [path rangeOfString:@"(?<=^browse/|^channel/)[A-Za-z0-9_-]+" options:NSRegularExpressionSearch];
    return browse.location == NSNotFound ? nil : @{ @"browseID" : [path substringWithRange:browse] };
}
