#import "PLLibrary.h"

#import "PLSong.h"
#import "YTJSON.h"
#import "YTMusicPage.h"

NSString *const PLListFavourites = @"favourites";
NSString *const PLListRecent = @"recent";
NSString *const PLListSaved = @"saved";
NSString *const PLListImported = @"imported";

static const NSUInteger MaxRecent = 200;

@implementation PLPlaylist
@synthesize playlistID = _playlistID;
@synthesize name = _name;
@synthesize songs = _songs;
@end

@interface PLLibrary ()
@property (nonatomic, copy) NSString *path;
@property (nonatomic, strong) NSMutableDictionary *lists;
@property (nonatomic, strong) NSMutableArray *allPlaylists;
@property (nonatomic, strong) NSMutableArray *allCards;
@end

static NSArray *SongsFromJSON(NSArray *json) {
    NSMutableArray *songs = [NSMutableArray array];
    for (id item in json) {
        PLSong *song = [PLSong songWithDictionary:item];
        if (song) [songs addObject:song];
    }
    return songs;
}

@implementation PLLibrary
@synthesize path = _path;
@synthesize lists = _lists;
@synthesize allPlaylists = _playlists;
@synthesize allCards = _cards;

- (instancetype)initWithPath:(NSString *)path {
    self = [super init];
    if (!self) return nil;
    self.path = path;
    self.lists = [NSMutableDictionary dictionary];
    self.allPlaylists = [NSMutableArray array];
    self.allCards = [NSMutableArray array];

    NSData *data = [NSData dataWithContentsOfFile:path];
    NSDictionary *json = data ? YTJSONObject(data, NULL) : nil;
    if (data && !json) {
        NSString *bad = [path stringByAppendingString:@".bad"];
        [[NSFileManager defaultManager] removeItemAtPath:bad error:NULL];
        [[NSFileManager defaultManager] moveItemAtPath:path toPath:bad error:NULL];
    }
    for (NSString *list in @[ PLListFavourites, PLListRecent, PLListSaved, PLListImported ]) {
        NSArray *songs = SongsFromJSON(YTValueAt(json, list, [NSArray class]));
        [self.lists setObject:[NSMutableArray arrayWithArray:songs] forKey:list];
    }
    for (id item in YTValueAt(json, @"playlists", [NSArray class])) {
        PLPlaylist *playlist = [[PLPlaylist alloc] init];
        playlist.playlistID = YTValueAt(item, @"id", [NSString class]);
        playlist.name = YTValueAt(item, @"name", [NSString class]);
        playlist.songs = SongsFromJSON(YTValueAt(item, @"songs", [NSArray class]));
        if (playlist.playlistID && playlist.name) [self.allPlaylists addObject:playlist];
    }
    for (id item in YTValueAt(json, @"cards", [NSArray class])) {
        YTCard *card = [YTCard cardWithDictionary:item];
        if (card) [self.allCards addObject:card];
    }
    return self;
}

- (void)save {
    NSMutableDictionary *json = [NSMutableDictionary dictionary];
    for (NSString *list in self.lists) [json setObject:[[self.lists objectForKey:list] valueForKey:@"dictionary"] forKey:list];
    NSMutableArray *playlists = [NSMutableArray array];
    for (PLPlaylist *playlist in self.allPlaylists) {
        [playlists addObject:@{
            @"id" : playlist.playlistID,
            @"name" : playlist.name,
            @"songs" : [playlist.songs valueForKey:@"dictionary"],
        }];
    }
    [json setObject:playlists forKey:@"playlists"];
    [json setObject:[self.allCards valueForKey:@"dictionary"] forKey:@"cards"];
    NSData *data = [NSJSONSerialization dataWithJSONObject:json options:0 error:NULL];
    [data writeToFile:self.path atomically:YES];
}

- (NSArray *)songsInList:(NSString *)list {
    return [NSArray arrayWithArray:[self.lists objectForKey:list]];
}

- (BOOL)isSong:(PLSong *)song inList:(NSString *)list {
    return song && [[self.lists objectForKey:list] containsObject:song];
}

- (void)setSong:(PLSong *)song inList:(NSString *)list to:(BOOL)isIn {
    if (!song) return;
    NSMutableArray *songs = [self.lists objectForKey:list];
    [songs removeObject:song];
    if (isIn) [songs insertObject:song atIndex:0];
    if ([list isEqualToString:PLListRecent]) {
        while ([songs count] > MaxRecent) [songs removeLastObject];
    }
    [self save];
}

- (NSArray *)playlists {
    return [NSArray arrayWithArray:self.allPlaylists];
}

- (NSArray *)cards {
    return [NSArray arrayWithArray:self.allCards];
}

static NSString *Trimmed(NSString *name) {
    return [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

- (PLPlaylist *)addPlaylistNamed:(NSString *)name songs:(NSArray *)songs {
    if ([Trimmed(name) length] == 0) return nil;
    PLPlaylist *playlist = [[PLPlaylist alloc] init];
    playlist.playlistID = [[NSProcessInfo processInfo] globallyUniqueString];
    playlist.name = Trimmed(name);
    playlist.songs = songs ?: [NSArray array];
    [self.allPlaylists addObject:playlist];
    [self save];
    return playlist;
}

- (void)renamePlaylist:(PLPlaylist *)playlist to:(NSString *)name {
    if ([Trimmed(name) length] == 0) return;
    playlist.name = Trimmed(name);
    [self save];
}

- (void)deletePlaylist:(PLPlaylist *)playlist {
    [self.allPlaylists removeObjectIdenticalTo:playlist];
    [self save];
}

- (void)addSongs:(NSArray *)songs toPlaylist:(PLPlaylist *)playlist {
    playlist.songs = [playlist.songs arrayByAddingObjectsFromArray:songs];
    [self save];
}

- (void)removeSongAt:(NSUInteger)index fromPlaylist:(PLPlaylist *)playlist {
    if (index >= [playlist.songs count]) return;
    NSMutableArray *songs = [NSMutableArray arrayWithArray:playlist.songs];
    [songs removeObjectAtIndex:index];
    playlist.songs = songs;
    [self save];
}

- (void)moveSongFrom:(NSUInteger)from to:(NSUInteger)to inPlaylist:(PLPlaylist *)playlist {
    if (from >= [playlist.songs count] || to >= [playlist.songs count]) return;
    NSMutableArray *songs = [NSMutableArray arrayWithArray:playlist.songs];
    [songs removeObjectAtIndex:from];
    [songs insertObject:[playlist.songs objectAtIndex:from] atIndex:to];
    playlist.songs = songs;
    [self save];
}

- (BOOL)hasCard:(NSString *)browseID {
    return browseID && [[self.allCards valueForKey:@"browseID"] containsObject:browseID];
}

- (void)setCard:(YTCard *)card kept:(BOOL)kept {
    for (NSUInteger i = [self.allCards count]; i > 0; i--) {
        if ([[[self.allCards objectAtIndex:i - 1] browseID] isEqualToString:card.browseID]) [self.allCards removeObjectAtIndex:i - 1];
    }
    if (kept) [self.allCards insertObject:card atIndex:0];
    [self save];
}

@end
