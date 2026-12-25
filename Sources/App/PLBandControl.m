#import "PLBandControl.h"

#import <UIKit/UIKit.h>

#import "PLBand.h"
#import "PLLibrary.h"
#import "PLLyricsLoader.h"
#import "PLPlayer.h"
#import "PLSettings.h"
#import "PLSong.h"
#import "PLSorting.h"
#import "PLStore.h"

/// Without a press for this long, in seconds, the title is the song's again. iOS lets a silent app run for
/// about 30.
static const NSTimeInterval Patience = 25;
/// Lines are shown this much early, in seconds, because they take a moment to reach the band. A guess until
/// it was seen.
static const double Lead = 0.7;

@interface PLBandControl ()
@property (nonatomic, weak) PLPlayer* player;
@property (nonatomic, copy) void (^changed)(void);
@property (nonatomic, strong) PLBandMenu* menu;
@property (nonatomic, strong) NSDate* lastPress;
@property (nonatomic) UIBackgroundTaskIdentifier backgroundTask;
@property (nonatomic, copy) NSArray* lyrics;
/// The song that `lyrics` belongs to.
@property (nonatomic, strong) PLSong* lyricsSong;
@property (nonatomic, copy) NSString* shownTitle;
@end

@implementation PLBandControl

- (instancetype)initWithPlayer:(PLPlayer*)player changed:(void (^)(void))changed
{
    self = [super init];
    if (!self)
        return nil;
    _player = player;
    _changed = [changed copy];
    _backgroundTask = UIBackgroundTaskInvalid;
    NSNotificationCenter* center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(playerDidChange) name:PLPlayerDidChange object:nil];
    [center addObserver:self selector:@selector(playerDidMove) name:PLPlayerDidMove object:nil];
    return self;
}

- (NSString*)title
{
    if (self.isChoosing)
        return self.menu.title;
    return self.words;
}

- (NSString*)detail
{
    if (self.isChoosing)
        return self.menu.detail;
    PLSong* song = self.player.song;
    if (!self.words)
        return nil;
    return song.artist.length ? [NSString stringWithFormat:@"%@ - %@", song.title, song.artist] : song.title;
}

- (void)showTitle
{
    NSString* title = self.title;
    if (title == self.shownTitle || [title isEqual:self.shownTitle])
        return;
    self.shownTitle = title;
    self.changed();
}

- (void)playerDidMove
{
    [self loadLyrics]; // The setting may have been turned on during the song.
    [self showTitle];
}

- (void)playerDidChange
{
    if (self.player.isPlaying)
        [self stopChoosing];
    [self loadLyrics];
    [self showTitle];
}

#pragma mark - Lyrics

- (NSString*)words
{
    PLPlayer* player = self.player;
    if (!PLSettings.bandLyrics || !player.isPlaying || player.isLoading
        || ![self.lyricsSong isEqual:player.song])
        return nil;
    return PLBandLyrics(self.lyrics, player.position + Lead);
}

- (void)loadLyrics
{
    PLSong* song = self.player.song;
    if (!PLSettings.bandLyrics || !song || !self.player.isPlaying || [song isEqual:self.lyricsSong])
        return;
    self.lyricsSong = song;
    self.lyrics = nil;
    PLLoadLyrics(song, ^(NSArray* lines, NSString* problem) {
        if (self.lyricsSong != song)
            return;
        self.lyrics = lines;
        [self showTitle];
    });
}

#pragma mark - Choosing a song

- (BOOL)isChoosing
{
    return self.menu && !self.player.isPlaying && -self.lastPress.timeIntervalSinceNow < Patience;
}

static PLGroup* List(NSString* name, NSArray<PLSong*>* songs)
{
    PLGroup* list = [[PLGroup alloc] init];
    list.name = name;
    list.songs = songs;
    return list;
}

- (NSArray<PLGroup*>*)lists
{
    PLStore* store = [PLStore shared];
    PLSong* song = self.player.song;
    NSMutableArray* lists = [NSMutableArray array];
    [lists addObject:List(@"Up next", song ? self.player.queue.upcomingItems : @[])];
    [lists addObject:List(@"Favourites", [store.library songsInList:PLListFavourites])];
    for (PLPlaylist* playlist in store.library.playlists)
        [lists addObject:List(playlist.name, playlist.songs)];
    [lists addObjectsFromArray:store.phonePlaylists ?: @[]];
    [lists addObject:List(@"Recently played", [store.library songsInList:PLListRecent])];
    [lists addObject:List(@"All songs", store.phoneSongs)];
    return lists;
}

- (BOOL)moveBy:(NSInteger)step
{
    if (!PLSettings.bandLists || self.player.isPlaying)
        return NO;
    if (self.isChoosing) {
        [self.menu moveBy:step];
    } else {
        // The first press only shows where one is.
        self.menu = [[PLBandMenu alloc] initWithLists:[self lists]];
        if (!self.menu)
            return NO;
    }
    [self wasPressed];
    return YES;
}

- (BOOL)choose
{
    if (!self.isChoosing)
        return NO;
    PLBandMenu* menu = self.menu;
    if ([menu choose]) {
        [self.player playSongs:menu.list.songs
                    startingAt:menu.songIndex
                      shuffled:NO]; // Ends the choosing, too.
    } else {
        [self wasPressed];
    }
    return YES;
}

- (void)wasPressed
{
    NSDate* press = [NSDate date];
    self.lastPress = press;
    // Keeps the app awake between two presses while the phone is locked.
    UIBackgroundTaskIdentifier earlier = self.backgroundTask;
    self.backgroundTask = [[UIApplication sharedApplication] beginBackgroundTaskWithExpirationHandler:^{
        [self stopChoosing];
        [self showTitle];
    }];
    if (earlier != UIBackgroundTaskInvalid)
        [[UIApplication sharedApplication] endBackgroundTask:earlier];
    [self showTitle];
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(Patience * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (self.lastPress != press)
                return;
            [self stopChoosing];
            [self showTitle];
        });
}

- (void)stopChoosing
{
    self.menu = nil;
    self.lastPress = nil;
    if (self.backgroundTask == UIBackgroundTaskInvalid)
        return;
    UIBackgroundTaskIdentifier task = self.backgroundTask;
    self.backgroundTask = UIBackgroundTaskInvalid;
    // Later, so that iOS does not halt the app before the title has reached the band, or a chosen song has
    // begun.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(),
        ^{ [[UIApplication sharedApplication] endBackgroundTask:task]; });
}

@end
