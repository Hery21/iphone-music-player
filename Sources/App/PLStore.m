#import "PLStore.h"

#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

#import "PLLibrary.h"
#import "PLReport.h"
#import "PLSong.h"
#import "PLSorting.h"

NSNotificationName const PLStoreDidChange = @"PLStoreDidChange";

@interface PLStore ()
@property (nonatomic, strong) PLLibrary *library;
@property (nonatomic, copy) NSArray<PLSong *> *phoneSongs;
@property (nonatomic, copy) NSArray<PLSong *> *musicAppSongs;
@property (nonatomic, copy) NSArray<PLGroup *> *phonePlaylists;
@property (nonatomic, copy) NSDictionary<NSString *, MPMediaItem *> *musicItems;
@property (nonatomic, copy) NSString *musicAppText;
@property (nonatomic) BOOL needsMusicAccess;
@property (nonatomic) BOOL isReading;
@property (nonatomic) BOOL readAgain;
@property (nonatomic, strong) dispatch_queue_t queue;
@end

static NSURL *Documents(void) {
    return [[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
}

static BOOL IsSoundFile(NSString *name) {
    return [@[ @"mp3", @"m4a", @"aac", @"flac", @"wav", @"aif", @"aiff", @"caf", @"m4b" ] containsObject:name.pathExtension.lowercaseString];
}

static NSString *SongIDOfItem(MPMediaItem *item) {
    return [NSString stringWithFormat:@"phone:%llu", item.persistentID];
}

static PLSong *SongOfItem(MPMediaItem *item) {
    PLSong *song = [[PLSong alloc] init];
    song.songID = SongIDOfItem(item);
    song.title = item.title ?: @"No title";
    song.artist = item.artist;
    song.album = item.albumTitle;
    song.duration = item.playbackDuration;
    return song;
}

static PLSong *SongOfFile(NSURL *file) {
    PLSong *song = PLSongMake(@"file", file.lastPathComponent, file.lastPathComponent.stringByDeletingPathExtension, nil);
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:file options:nil];
    song.duration = MAX(0, CMTimeGetSeconds(asset.duration));
    if (!isfinite(song.duration)) song.duration = 0;
    for (AVMetadataItem *item in asset.commonMetadata) {
        NSString *text = item.stringValue;
        if (!text.length) continue;
        if ([item.commonKey isEqualToString:AVMetadataCommonKeyTitle]) song.title = text;
        if ([item.commonKey isEqualToString:AVMetadataCommonKeyArtist]) song.artist = text;
        if ([item.commonKey isEqualToString:AVMetadataCommonKeyAlbumName]) song.album = text;
    }
    return song;
}

@implementation PLStore

+ (PLStore *)shared {
    static PLStore *store;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ store = [[PLStore alloc] init]; });
    return store;
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _library = [[PLLibrary alloc] initWithPath:[[self folderNamed:@"Library"] URLByAppendingPathComponent:@"library.json"].path];
    _queue = dispatch_queue_create("store", DISPATCH_QUEUE_SERIAL);
    _musicAppText = @"Not read yet";
    [self collectSongs];
    return self;
}

- (NSURL *)folderNamed:(NSString *)name {
    NSFileManager *files = [NSFileManager defaultManager];
    NSURL *support = [files URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *folder = [support URLByAppendingPathComponent:name isDirectory:YES];
    if (![files fileExistsAtPath:folder.path]) {
        [files createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:NULL];
        // Songs can be fetched again, and would fill up a backup.
        if (![name isEqualToString:@"Library"]) [folder setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:NULL];
    }
    return folder;
}

- (void)changed {
    [self collectSongs];
    [[NSNotificationCenter defaultCenter] postNotificationName:PLStoreDidChange object:self];
}

- (void)collectSongs {
    NSMutableArray *songs = [NSMutableArray arrayWithArray:self.musicAppSongs ?: @[]];
    [songs addObjectsFromArray:[self.library songsInList:PLListImported]];
    [songs addObjectsFromArray:[self.library songsInList:PLListSaved]];
    self.phoneSongs = PLSongsByTitle(songs);
}

#pragma mark - Reading

- (void)read {
    if (self.isReading) {
        self.readAgain = YES;
        return;
    }
    self.isReading = YES;
    if (!self.phoneSongs.count) [self changed]; // The page says that songs are on their way.
    [MPMediaLibrary requestAuthorization:^(MPMediaLibraryAuthorizationStatus status) {
        dispatch_async(self.queue, ^{ [self readWithMusicApp:status == MPMediaLibraryAuthorizationStatusAuthorized]; });
    }];
}

/// On the store's own queue: thousands of songs take a while.
- (void)readWithMusicApp:(BOOL)allowed {
    NSMutableArray *songs = [NSMutableArray array], *playlists = [NSMutableArray array];
    NSMutableDictionary *items = [NSMutableDictionary dictionary];
    NSUInteger others = 0;
    for (MPMediaItem *item in allowed ? [MPMediaQuery songsQuery].items : @[]) {
        if (!item.assetURL) {
            others++;
            continue;
        }
        PLSong *song = SongOfItem(item);
        [songs addObject:song];
        items[song.songID] = item;
    }
    for (MPMediaItemCollection *playlist in allowed ? [MPMediaQuery playlistsQuery].collections : @[]) {
        PLGroup *group = [[PLGroup alloc] init];
        NSMutableArray *inPlaylist = [NSMutableArray array];
        for (MPMediaItem *item in playlist.items) {
            if (item.assetURL) [inPlaylist addObject:SongOfItem(item)];
        }
        group.name = [playlist valueForProperty:MPMediaPlaylistPropertyName] ?: @"No name";
        group.songs = inPlaylist;
        if (inPlaylist.count) [playlists addObject:group];
    }
    NSString *text = !allowed ? @"No access to the Music app"
                     : others ? [NSString stringWithFormat:@"%lu songs, and %lu that only the Music app can play", (unsigned long)songs.count, (unsigned long)others]
                              : [NSString stringWithFormat:@"%lu songs", (unsigned long)songs.count];
    NSArray<NSURL *> *files = [self soundFiles];
    dispatch_async(dispatch_get_main_queue(), ^{
        self.musicAppSongs = songs;
        self.musicItems = items;
        self.phonePlaylists = playlists;
        self.needsMusicAccess = !allowed;
        if (![text isEqualToString:self.musicAppText]) PLLog(@"Music app: %@, %lu playlists", text, (unsigned long)playlists.count);
        self.musicAppText = text;
        [self compareFiles:files];
    });
}

- (NSArray<NSURL *> *)soundFiles {
    NSFileManager *files = [NSFileManager defaultManager];
    // "Open in…" puts files into a folder of its own.
    NSURL *inbox = [Documents() URLByAppendingPathComponent:@"Inbox"];
    for (NSURL *file in [files contentsOfDirectoryAtURL:inbox includingPropertiesForKeys:nil options:0 error:NULL]) {
        if (IsSoundFile(file.path)) [self moveOrCopy:file move:YES];
    }
    NSMutableArray *found = [NSMutableArray array];
    for (NSURL *file in [files contentsOfDirectoryAtURL:Documents() includingPropertiesForKeys:nil options:0 error:NULL]) {
        if (IsSoundFile(file.path)) [found addObject:file];
    }
    return found;
}

/// Reads the tags of new files, and forgets songs whose file is gone.
- (void)compareFiles:(NSArray<NSURL *> *)files {
    NSSet *names = [NSSet setWithArray:[files valueForKey:@"lastPathComponent"]];
    NSMutableSet *known = [NSMutableSet set];
    for (PLSong *song in [self.library songsInList:PLListImported]) {
        if ([names containsObject:song.fileName]) {
            [known addObject:song.fileName];
        } else {
            [self.library setSong:song inList:PLListImported to:NO];
        }
    }
    for (PLSong *song in [self.library songsInList:PLListSaved]) {
        NSURL *file = [self savedFileOfVideo:song.videoID extension:@"m4a"];
        if (![[NSFileManager defaultManager] fileExistsAtPath:file.path]) [self.library setSong:song inList:PLListSaved to:NO];
    }
    dispatch_async(self.queue, ^{
        NSMutableArray *songs = [NSMutableArray array];
        for (NSURL *file in files) {
            if (![known containsObject:file.lastPathComponent]) [songs addObject:SongOfFile(file)];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            for (PLSong *song in songs) [self.library setSong:song inList:PLListImported to:YES];
            if (songs.count) PLLog(@"%lu new files", (unsigned long)songs.count);
            self.isReading = NO;
            [self changed];
            if (self.readAgain) {
                self.readAgain = NO;
                [self read];
            }
        });
    });
}

- (void)moveOrCopy:(NSURL *)file move:(BOOL)move {
    NSFileManager *files = [NSFileManager defaultManager];
    NSString *name = file.lastPathComponent;
    NSURL *target = [Documents() URLByAppendingPathComponent:name];
    for (int i = 2; [files fileExistsAtPath:target.path]; i++) {
        NSString *numbered = [NSString stringWithFormat:@"%@ %d.%@", name.stringByDeletingPathExtension, i, name.pathExtension];
        target = [Documents() URLByAppendingPathComponent:numbered];
    }
    NSError *error = nil;
    BOOL done = move ? [files moveItemAtURL:file toURL:target error:&error] : [files copyItemAtURL:file toURL:target error:&error];
    if (!done) PLLog(@"Could not take in a file: %@", PLDescribe(error));
}

- (void)importFile:(NSURL *)url {
    if (!IsSoundFile(url.path)) return;
    BOOL isInInbox = [url.path containsString:@"/Documents/Inbox/"];
    if (!isInInbox && ![url.path hasPrefix:Documents().path]) {
        BOOL scoped = [url startAccessingSecurityScopedResource];
        [self moveOrCopy:url move:NO];
        if (scoped) [url stopAccessingSecurityScopedResource];
    }
    [self read];
}

#pragma mark - Files

- (NSURL *)savedFileOfVideo:(NSString *)videoID extension:(NSString *)extension {
    return [[self folderNamed:@"Saved"] URLByAppendingPathComponent:[videoID stringByAppendingPathExtension:extension]];
}

- (MPMediaItem *)musicItemOfSong:(PLSong *)song {
    return song.songID ? self.musicItems[song.songID] : nil;
}

- (NSURL *)localURLOfSong:(PLSong *)song {
    if (song.videoID) return [self.library isSong:song inList:PLListSaved] ? [self savedFileOfVideo:song.videoID extension:@"m4a"] : nil;
    if (song.fileName) return [Documents() URLByAppendingPathComponent:song.fileName];
    return [self musicItemOfSong:song].assetURL;
}

- (BOOL)isOnPhone:(PLSong *)song {
    return song && (!song.videoID || [self.library isSong:song inList:PLListSaved]);
}

- (unsigned long long)savedSize {
    unsigned long long size = 0;
    NSArray *keys = @[ NSURLFileSizeKey ];
    for (NSURL *file in [[NSFileManager defaultManager] contentsOfDirectoryAtURL:[self folderNamed:@"Saved"]
                                                     includingPropertiesForKeys:keys
                                                                        options:0
                                                                          error:NULL]) {
        size += [[file resourceValuesForKeys:keys error:NULL][NSURLFileSizeKey] unsignedLongLongValue];
    }
    return size;
}

- (void)removeSavedSong:(PLSong *)song {
    if (!song.videoID) return;
    for (NSString *extension in @[ @"m4a", @"jpg" ]) {
        [[NSFileManager defaultManager] removeItemAtURL:[self savedFileOfVideo:song.videoID extension:extension] error:NULL];
    }
    [self.library setSong:song inList:PLListSaved to:NO];
    [self changed];
}

- (void)deleteImportedSong:(PLSong *)song {
    if (!song.fileName) return;
    [[NSFileManager defaultManager] removeItemAtURL:[self localURLOfSong:song] error:NULL];
    [self.library setSong:song inList:PLListImported to:NO];
    [self changed];
}

#if PL_DEMO
- (void)useDemoSongs:(NSArray<PLSong *> *)songs {
    self.musicAppSongs = songs;
    self.musicAppText = @"412 songs";
    [self changed];
}
#endif

@end
