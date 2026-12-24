#import "PLSaver.h"

#import <UIKit/UIKit.h>

#import "PLLibrary.h"
#import "PLReport.h"
#import "PLSavedAudio.h"
#import "PLSong.h"
#import "PLStore.h"
#import "PLStreamLoader.h"
#import "YTJSON.h"

/// After this many refusals in a row the rest is given up: YouTube does not want to be asked now.
static const NSUInteger MaxFailures = 3;
/// A mix of many hours would not fit into the memory of an iPhone 5s.
static const NSUInteger MaxBytes = 90 * 1000 * 1000;

@interface PLSaver ()
@property (nonatomic, strong) NSMutableArray<PLSong *> *waiting;
@property (nonatomic, strong) PLSong *song;
@property (nonatomic) double progress;
@property (nonatomic, copy) NSString *problem;
@property (nonatomic) NSUInteger failures;
@property (nonatomic, strong) PLSavedAudio *audio;
@property (nonatomic) NSUInteger bytes;
@property (nonatomic) UIBackgroundTaskIdentifier backgroundTask;
@end

@implementation PLSaver

+ (PLSaver *)shared {
    static PLSaver *saver;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        saver = [[PLSaver alloc] init];
        saver.waiting = [NSMutableArray array];
        saver.backgroundTask = UIBackgroundTaskInvalid;
    });
    return saver;
}

- (void)saveSongs:(NSArray<PLSong *> *)songs {
    for (PLSong *song in songs) {
        if (song.videoID && ![[PLStore shared] isOnPhone:song] && ![self isWaiting:song]) [self.waiting addObject:song];
    }
    self.failures = 0;
    self.problem = nil;
    if (!self.song) [self next];
    [self changed];
}

- (void)cancel {
    [self.waiting removeAllObjects];
    self.song = nil;
    [self next];
}

- (BOOL)isWaiting:(PLSong *)song {
    return [song isEqual:self.song] || [self.waiting containsObject:song];
}

- (NSUInteger)waitingCount {
    return self.waiting.count + (self.song ? 1 : 0);
}

- (void)changed {
    [[NSNotificationCenter defaultCenter] postNotificationName:PLStoreDidChange object:self];
}

- (void)next {
    self.audio = nil;
    self.bytes = 0;
    self.progress = 0;
    self.song = self.waiting.firstObject;
    if (!self.song) {
        [self endBackgroundTask];
        return [self changed];
    }
    [self.waiting removeObjectAtIndex:0];
    [self beginBackgroundTask];
    [self changed];

    PLSong *song = self.song;
    PLLoadStream(song.videoID, ^(PLStream *stream, NSError *error) {
        if (song != self.song) return;
        if (!stream) return [self failWithError:error];
        if (!stream.sound) return [self failWithError:YTError(@"YouTube has no sound without picture for it")];
        song.loudness = stream.loudness;
        PLSendForStream(stream.sound, ^(NSData *data, NSError *error) {
            if (song != self.song) return;
            NSString *playlist = data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
            NSArray *pieces = playlist ? PLPiecesOfPlaylist(playlist, stream.sound, &error) : nil;
            if (!pieces) return [self failWithError:error];
            self.audio = [[PLSavedAudio alloc] init];
            [self loadPiece:0 of:pieces song:song];
        });
    });
}

- (void)loadPiece:(NSUInteger)index of:(NSArray<NSURL *> *)pieces song:(PLSong *)song {
    if (index == pieces.count) return [self loadCoverOfSong:song];
    PLSendForStream(pieces[index], ^(NSData *data, NSError *error) {
        if (song != self.song) return;
        if (!data || ![self.audio addPiece:data error:&error]) {
            PLForgetStream(song.videoID);
            return [self failWithError:error];
        }
        self.bytes += data.length;
        if (self.bytes > MaxBytes) return [self failWithError:YTError(@"It is too long to be saved")];
        self.progress = (index + 1.0) / pieces.count;
        if (index % 5 == 4) [self changed];
        [self loadPiece:index + 1 of:pieces song:song];
    });
}

- (void)loadCoverOfSong:(PLSong *)song {
    NSURL *url = song.imageURL ? [NSURL URLWithString:song.imageURL] : nil;
    if (!url) return [self writeSong:song cover:nil];
    // A song without its cover is better than none.
    PLSend([NSURLRequest requestWithURL:url], ^(NSData *data, NSError *error) {
        if (song != self.song) return;
        UIImage *image = data ? [UIImage imageWithData:data] : nil;
        [self writeSong:song cover:image ? UIImageJPEGRepresentation(image, 0.85) : nil];
    });
}

- (void)writeSong:(PLSong *)song cover:(NSData *)cover {
    PLStore *store = [PLStore shared];
    NSData *file = [self.audio fileWithTitle:song.title artist:song.artist album:song.album cover:cover];
    NSError *error = nil;
    if (![file writeToURL:[store savedFileOfVideo:song.videoID extension:@"m4a"] options:NSDataWritingAtomic error:&error]) {
        return [self failWithError:error];
    }
    [cover writeToURL:[store savedFileOfVideo:song.videoID extension:@"jpg"] atomically:YES];
    PLLog(@"Saved \"%@\": %.0f s, %.1f MB", song.title, self.audio.duration, file.length / 1e6);
    if (song.duration <= 0) song.duration = self.audio.duration;
    self.failures = 0;
    self.problem = nil;
    [store.library setSong:song inList:PLListSaved to:YES];
    [store changed];
    [self next];
}

- (void)failWithError:(NSError *)error {
    PLLog(@"Not saved \"%@\": %@", self.song.title, PLDescribe(error));
    self.problem = [NSString stringWithFormat:@"%@: %@", self.song.title, error.localizedDescription ?: @"it did not work"];
    if (++self.failures >= MaxFailures) {
        PLLog(@"Gave up %lu more", (unsigned long)self.waiting.count);
        [self.waiting removeAllObjects];
    }
    [self next];
}

- (void)beginBackgroundTask {
    if (self.backgroundTask != UIBackgroundTaskInvalid) return;
    self.backgroundTask = [[UIApplication sharedApplication] beginBackgroundTaskWithExpirationHandler:^{ [self endBackgroundTask]; }];
}

- (void)endBackgroundTask {
    if (self.backgroundTask == UIBackgroundTaskInvalid) return;
    [[UIApplication sharedApplication] endBackgroundTask:self.backgroundTask];
    self.backgroundTask = UIBackgroundTaskInvalid;
}

@end
