#import "PLPlayer.h"

#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>

#import "PLEqualizer.h"
#import "PLEqualizerTap.h"
#import "PLFade.h"
#import "PLLibrary.h"
#import "PLPictures.h"
#import "PLQuality.h"
#import "PLReport.h"
#import "PLSong.h"
#import "PLSorting.h"
#import "PLStore.h"
#import "PLStreamLoader.h"
#import "PLText.h"
#import "YTInnerTube.h"
#import "YTJSON.h"
#import "YTMusicPage.h"
#import "YTPlayerInfo.h"

NSNotificationName const PLPlayerDidChange = @"PLPlayerDidChange";
NSNotificationName const PLPlayerDidMove = @"PLPlayerDidMove";
NSNotificationName const PLPlayerDidSkip = @"PLPlayerDidSkip";

/// A song that stands still this long, in seconds, is given up.
static const NSTimeInterval Patience = 45;
/// How often a song that was playing may get a new address before it is given up.
static const NSUInteger MaxReloads = 2;
/// After this many songs in a row that cannot be played, stop instead of trying the whole queue.
static const NSUInteger MaxFailures = 3;
/// How many songs follow by themselves when the queue has none left.
static const NSUInteger MoreSongs = 25;

// Undocumented, but the only way to give AVPlayer's own requests a user agent.
static NSString *const AssetHeadersKey = @"AVURLAssetHTTPHeaderFieldsKey";
static NSString *const KeepsPlayingKey = @"keepsPlaying", *const EqualizerKey = @"equalizer", *const CrossfadeKey = @"crossfade";

@interface PLPlayer ()
@property (nonatomic, strong) AVPlayer *player;
/// The two take turns, so that a song can begin while the one before it ends.
@property (nonatomic, strong) AVPlayer *otherPlayer;
/// The volume of the song when it is not fading, and of the one that ends.
@property (nonatomic) double volume;
@property (nonatomic) double endingVolume;
/// How long the present fade takes. 0 if there is none.
@property (nonatomic) double fade;
@property (nonatomic, strong) NSDate *fadeDate;
@property (nonatomic, strong) NSTimer *fadeTimer;
@property (nonatomic, strong) PLQueue *queue;
@property (nonatomic) BOOL isPlaying;
@property (nonatomic) double position;
@property (nonatomic) double pretendedDuration;
@property (nonatomic, copy) NSString *quality;
@property (nonatomic, copy) NSString *problem;
/// Counts the times a song was begun, so that late answers for an earlier one can be told apart.
@property (nonatomic) NSUInteger turn;
/// The song is open in the player, or on its way there.
@property (nonatomic) BOOL isOpen;
/// Where to go once the song is ready.
@property (nonatomic) double startPosition;
@property (nonatomic) BOOL isSeeking;
/// What to try if the present stream does not open.
@property (nonatomic, strong) NSURL *fallback;
@property (nonatomic, copy) NSString *source;
@property (nonatomic) NSUInteger reloads;
@property (nonatomic) NSUInteger failures;
@property (nonatomic) BOOL preparedNext;
@property (nonatomic, strong) NSDate *lastProgress;
@property (nonatomic) BOOL wasInBackground;
@property (nonatomic) BOOL pausedByInterruption;
@property (nonatomic, strong) UIImage *cover;
@property (nonatomic) UIBackgroundTaskIdentifier backgroundTask;
@end

@implementation PLPlayer

+ (PLPlayer *)shared {
    static PLPlayer *player;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ player = [[PLPlayer alloc] init]; });
    return player;
}

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    [[NSUserDefaults standardUserDefaults] registerDefaults:@{ KeepsPlayingKey : @YES, CrossfadeKey : @4 }];
    NSArray *gains = [[NSUserDefaults standardUserDefaults] arrayForKey:EqualizerKey];
    _equalizer = gains.count == PLEqualizerBands ? gains : PLEqualizerGainsOfPreset(@"Off");
    PLTapSetGains(_equalizer);
    _player = [self makePlayer];
    _otherPlayer = [self makePlayer];
    _volume = 1;
    _backgroundTask = UIBackgroundTaskInvalid;
    __weak typeof(self) weakSelf = self;
    [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *timer) { [weakSelf checkClock]; }];
    // AVFoundation may send these on any thread.
    void (^observe)(NSNotificationName, void (^)(NSNotification *)) = ^(NSNotificationName name, void (^block)(NSNotification *)) {
        [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:block];
    };
    observe(AVPlayerItemDidPlayToEndTimeNotification, ^(NSNotification *notification) { [weakSelf itemDidEnd:notification]; });
    observe(AVPlayerItemFailedToPlayToEndTimeNotification, ^(NSNotification *notification) { [weakSelf itemDidStop:notification]; });
    observe(AVPlayerItemNewErrorLogEntryNotification, ^(NSNotification *notification) { [weakSelf itemDidLogError:notification]; });
    observe(AVAudioSessionInterruptionNotification, ^(NSNotification *notification) { [weakSelf audioWasInterrupted:notification]; });
    observe(AVAudioSessionRouteChangeNotification, ^(NSNotification *notification) { [weakSelf audioRouteDidChange:notification]; });
    observe(AVAudioSessionMediaServicesWereResetNotification, ^(NSNotification *notification) { [weakSelf soundSystemWasReset]; });
    [self addRemoteCommands];
    return self;
}

- (AVPlayer *)makePlayer {
    AVPlayer *player = [[AVPlayer alloc] init];
    [player addObserver:self forKeyPath:@"currentItem.status" options:0 context:NULL];
    __weak typeof(self) weakSelf = self;
    __weak AVPlayer *weakPlayer = player;
    [player addPeriodicTimeObserverForInterval:CMTimeMake(1, 2)
                                         queue:dispatch_get_main_queue()
                                    usingBlock:^(CMTime time) {
                                        if (weakPlayer && weakPlayer == weakSelf.player) [weakSelf timeIs:CMTimeGetSeconds(time)];
                                    }];
    return player;
}

- (PLSong *)song {
    return [self.queue currentItem];
}

- (double)duration {
    if (self.pretendedDuration > 0) return self.pretendedDuration;
    double duration = CMTimeGetSeconds(self.player.currentItem.duration);
    return isfinite(duration) && duration > 0 ? duration : self.song.duration;
}

- (BOOL)isLoading {
    return self.isPlaying && self.song && self.player.currentItem.status != AVPlayerItemStatusReadyToPlay && self.pretendedDuration <= 0;
}

- (void)changed {
    [self updateNowPlaying];
    [[NSNotificationCenter defaultCenter] postNotificationName:PLPlayerDidChange object:self];
}

#pragma mark - The queue

- (void)playSongs:(NSArray<PLSong *> *)songs startingAt:(NSUInteger)index shuffled:(BOOL)shuffled {
    if (!songs.count) return;
    PLRepeat repeat = self.queue ? self.queue.repeat : PLRepeatOff;
    self.queue = [[PLQueue alloc] initWithItems:songs startingAt:index shuffled:shuffled];
    self.queue.repeat = repeat;
    self.failures = 0;
    self.isPlaying = YES;
    [self beginSongAt:0];
}

- (void)next {
    [self.queue skipToNext];
    self.failures = 0;
    [self beginSongAt:0];
}

- (void)previous {
    if (!self.song || self.position <= 3) {
        [self.queue skipToPrevious];
        self.failures = 0;
        [self beginSongAt:0];
    } else {
        [self seekTo:0];
    }
}

- (void)skipToUpcomingAt:(NSUInteger)index {
    [self.queue skipToUpcomingAt:index];
    self.failures = 0;
    self.isPlaying = YES;
    [self beginSongAt:0];
}

- (void)removeUpcomingAt:(NSUInteger)index {
    [self.queue removeUpcomingAt:index];
    [self queueDidChange];
}

- (void)moveUpcomingFrom:(NSUInteger)from to:(NSUInteger)to {
    [self.queue moveUpcomingFrom:from to:to];
    [self queueDidChange];
}

- (void)playNext:(NSArray<PLSong *> *)songs {
    if (!self.song) return [self playSongs:songs startingAt:0 shuffled:NO];
    for (PLSong *song in songs.reverseObjectEnumerator) [self.queue playNext:song];
    [self queueDidChange];
}

- (void)addToEnd:(NSArray<PLSong *> *)songs {
    if (!self.song) return [self playSongs:songs startingAt:0 shuffled:NO];
    for (PLSong *song in songs) [self.queue addToEnd:song];
    [self queueDidChange];
}

- (void)toggleShuffle {
    self.queue.shuffled = !self.queue.shuffled;
    [self queueDidChange];
}

- (void)changeRepeat {
    self.queue.repeat = (self.queue.repeat + 1) % 3;
    [self changed];
}

/// Another song may come next now.
- (void)queueDidChange {
    self.preparedNext = NO;
    [self changed];
}

- (BOOL)keepsPlaying {
    return [[NSUserDefaults standardUserDefaults] boolForKey:KeepsPlayingKey];
}

- (void)setKeepsPlaying:(BOOL)keepsPlaying {
    [[NSUserDefaults standardUserDefaults] setBool:keepsPlaying forKey:KeepsPlayingKey];
}

- (double)crossfade {
    return [[NSUserDefaults standardUserDefaults] doubleForKey:CrossfadeKey];
}

- (void)setCrossfade:(double)crossfade {
    [[NSUserDefaults standardUserDefaults] setDouble:crossfade forKey:CrossfadeKey];
}

- (void)setEqualizer:(NSArray<NSNumber *> *)equalizer {
    _equalizer = [equalizer copy];
    [[NSUserDefaults standardUserDefaults] setObject:_equalizer forKey:EqualizerKey];
    PLTapSetGains(_equalizer);
    [self useEqualizer];
}

/// Leaves the sound entirely alone while the equalizer is off, so that lossless songs stay lossless.
- (void)useEqualizer {
    AVPlayerItem *item = self.player.currentItem;
    AVURLAsset *asset = (AVURLAsset *)item.asset;
    // Asking for the tracks before they are loaded would make the app wait.
    if (![asset isKindOfClass:[AVURLAsset class]] || [asset statusOfValueForKey:@"tracks" error:NULL] != AVKeyValueStatusLoaded) return;
    BOOL isOff = [PLEqualizerPresetOfGains(self.equalizer) isEqualToString:@"Off"];
    if (isOff) {
        item.audioMix = nil;
    } else if (!item.audioMix) {
        item.audioMix = PLEqualizedMix([asset tracksWithMediaType:AVMediaTypeAudio].firstObject);
    }
}

#pragma mark - Beginning a song

- (void)beginSongAt:(double)position {
    [self endFade];
    self.turn++;
    self.isOpen = NO;
    self.fallback = nil;
    [self.player replaceCurrentItemWithPlayerItem:nil];
    self.position = self.startPosition = position;
    self.reloads = 0;
    self.preparedNext = NO;
    self.wasInBackground = NO;
    self.isSeeking = NO;
    self.source = nil;
    self.quality = nil;
    self.cover = nil;
    self.lastProgress = [NSDate date];
    PLSong *song = self.song;
    if (!song) {
        self.isPlaying = NO;
        [self endBackgroundTask];
        return [self changed];
    }
    [self loadCover];
    if (self.isPlaying) [self openSong];
    [self changed];
}

- (void)loadCover {
    PLSong *song = self.song;
    PLLoadCover(song, 300, ^(UIImage *image) {
        if (song != self.song || !image) return;
        self.cover = image;
        [self updateNowPlaying];
    });
}

- (void)openSong {
    PLSong *song = self.song;
    NSUInteger turn = self.turn;
    self.isOpen = YES;
    self.lastProgress = [NSDate date];
    [self activateSound];
    // No sound plays while a song loads, so iOS would halt the app if the phone is locked.
    [self beginBackgroundTask];
    NSURL *file = [[PLStore shared] localURLOfSong:song];
    if (file) {
        self.volume = YTVolumeForLoudness(song.loudness);
        [self setVolumes];
        [self openURL:file source:@"on this phone"];
        return [self readQualityOf:(AVURLAsset *)self.player.currentItem.asset];
    }
    if (!song.videoID && [PLStore shared].isReading) {
        // Right after the start the songs are not known yet.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (turn == self.turn) [self openSong];
        });
        return;
    }
    if (!song.videoID) return [self failWithText:@"This song is no longer on this phone"];
    PLLoadStream(song.videoID, ^(PLStream *stream, NSError *error) {
        if (turn != self.turn) return;
        if (!stream) return [self failWithText:PLDescribe(error)];
        self.volume = YTVolumeForLoudness(stream.loudness);
        [self setVolumes];
        self.fallback = stream.sound ? stream.master : nil;
        // The parts of a stream do not say how they are encoded, but YouTube did. It is the AAC sound in both playlists.
        self.quality = PLQualityText('aac ', stream.sound ? stream.bitsPerSecond : 0, 0, 0);
        [self openURL:stream.sound ?: stream.master source:stream.sound ? @"sound only" : @"with picture"];
    });
}

/// Files say themselves how they are encoded.
- (void)readQualityOf:(AVURLAsset *)asset {
    NSUInteger turn = self.turn;
    [asset loadValuesAsynchronouslyForKeys:@[ @"tracks" ] completionHandler:^{
        if ([asset statusOfValueForKey:@"tracks" error:NULL] != AVKeyValueStatusLoaded) return;
        AVAssetTrack *track = [asset tracksWithMediaType:AVMediaTypeAudio].firstObject;
        CMFormatDescriptionRef format = (__bridge CMFormatDescriptionRef)track.formatDescriptions.firstObject;
        if (!format) return;
        const AudioStreamBasicDescription *details = CMAudioFormatDescriptionGetStreamBasicDescription(format);
        FourCharCode codec = CMFormatDescriptionGetMediaSubType(format);
        // Lossless formats give the size of their samples as a number from 1 to 4.
        static const int bits[] = { 0, 16, 20, 24, 32 };
        int size = !details ? 0 : codec == kAudioFormatLinearPCM ? (int)details->mBitsPerChannel : details->mFormatFlags <= 4 ? bits[details->mFormatFlags] : 0;
        NSString *quality = PLQualityText(codec, track.estimatedDataRate, details ? details->mSampleRate : 0, size);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (turn != self.turn) return;
            self.quality = quality;
            [self useEqualizer];
            [self changed];
        });
    }];
}

- (void)openURL:(NSURL *)url source:(NSString *)source {
    self.source = source;
    self.lastProgress = [NSDate date];
    BOOL isStream = [url.scheme isEqualToString:@"https"];
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:isStream ? @{ AssetHeadersKey : @{ @"User-Agent" : YTPlayerUserAgent() } } : nil];
    [self.player replaceCurrentItemWithPlayerItem:[AVPlayerItem playerItemWithAsset:asset]];
    if (self.isPlaying) [self.player play];
}

- (void)itemIsReady {
    [self endBackgroundTask];
    double position = self.startPosition;
    self.startPosition = 0;
    if (position > 0) [self seekTo:position];
    if (!self.cover) [self loadCover];
    [self changed];
    [self extendQueue];
}

#pragma mark - Playing

- (void)toggle {
    [self setPlaying:!self.isPlaying];
}

- (void)pause {
    [self setPlaying:NO];
}

- (void)setPlaying:(BOOL)playing {
    self.pausedByInterruption = NO;
    if (!self.song) return;
    self.isPlaying = playing;
    self.lastProgress = [NSDate date];
    if (!playing) {
        [self endFade];
        [self.player pause];
    } else if (!self.isOpen) {
        [self openSong];
    } else {
        [self activateSound];
        [self.player play];
    }
    [self changed];
}

- (void)activateSound {
    NSError *error = nil;
    AVAudioSession *session = [AVAudioSession sharedInstance];
    if (![session setCategory:AVAudioSessionCategoryPlayback error:&error] || ![session setActive:YES error:&error]) {
        PLLog(@"No sound: %@", PLDescribe(error));
    }
}

- (void)seekTo:(double)position {
    if (!self.song) return;
    [self endFade];
    position = MAX(0, self.duration > 0 ? MIN(position, self.duration - 1) : position);
    self.position = position;
    self.lastProgress = [NSDate date];
    if (self.player.currentItem.status != AVPlayerItemStatusReadyToPlay) {
        self.startPosition = position;
        return [self changed];
    }
    self.isSeeking = YES;
    NSUInteger turn = self.turn;
    [self.player seekToTime:CMTimeMakeWithSeconds(position, 600)
              toleranceBefore:CMTimeMake(1, 2)
               toleranceAfter:CMTimeMake(1, 2)
            completionHandler:^(BOOL finished) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (turn != self.turn || !finished) return;
                    self.isSeeking = NO;
                    [self changed];
                });
            }];
    [self changed];
}

- (void)timeIs:(double)position {
    // Before the jump to the start position, the song is still at 0.
    if (!self.song || !isfinite(position) || self.isSeeking || self.startPosition > 0 || !self.player.currentItem) return;
    if (position > self.position) self.lastProgress = [NSDate date];
    self.position = position;
    if ([UIApplication sharedApplication].applicationState == UIApplicationStateBackground) self.wasInBackground = YES;
    if (position > 10 && !self.preparedNext) [self prepareNext];
    double fade = [self fadeAt:position];
    if (fade > 0) return [self fadeIntoNextSong:fade];
    [[NSNotificationCenter defaultCenter] postNotificationName:PLPlayerDidMove object:self];
}

#pragma mark - Crossfade

/// How long to fade into the next song from here, or 0 if it is not yet time or not possible.
- (double)fadeAt:(double)position {
    double wanted = self.crossfade, duration = CMTimeGetSeconds(self.player.currentItem.duration), rest = duration - position;
    if (wanted <= 0 || self.fade > 0 || !self.isPlaying || self.sleepsAfterSong || self.queue.repeat == PLRepeatOne) return 0;
    // At the very end, the usual way to the next song is as good. Less than the half second between two looks here, so that none is missed.
    if (!isfinite(duration) || rest > wanted || rest < 0.3) return 0;
    PLSong *next = self.queue.upcomingItems.firstObject;
    double fade = PLFadeBetween(self.song, duration, next, self.queue.shuffled, wanted);
    if (fade <= 0 || rest > fade) return 0;
    BOOL isThere = [[PLStore shared] localURLOfSong:next] || (next.videoID && !PLYouTubeIsRefusing());
    return isThere ? rest : 0;
}

/// The present song plays on to its end by itself, ever softer, while the next one is already the player's song.
- (void)fadeIntoNextSong:(double)fade {
    [self songDidFinish:@"faded into the next"];
    AVPlayer *ending = self.player;
    self.endingVolume = self.volume;
    self.player = self.otherPlayer;
    self.otherPlayer = ending;
    [self.queue advance];
    [self beginSongAt:0];
    if (!self.isPlaying) return [ending replaceCurrentItemWithPlayerItem:nil];
    self.fade = fade;
    self.fadeDate = [NSDate date];
    [self setVolumes];
    __weak typeof(self) weakSelf = self;
    self.fadeTimer = [NSTimer timerWithTimeInterval:0.05 repeats:YES block:^(NSTimer *timer) { [weakSelf setVolumes]; }];
    // Also while the user scrolls.
    [[NSRunLoop mainRunLoop] addTimer:self.fadeTimer forMode:NSRunLoopCommonModes];
}

- (void)setVolumes {
    if (self.fade <= 0) {
        self.player.volume = (float)self.volume;
        return;
    }
    // A stream may take a moment to begin, and then fades in from there.
    BOOL isReady = self.player.currentItem.status == AVPlayerItemStatusReadyToPlay;
    double played = isReady ? CMTimeGetSeconds(self.player.currentTime) : 0;
    double rest = self.fade + self.fadeDate.timeIntervalSinceNow;
    self.player.volume = (float)(self.volume * PLFadeGain(played, self.fade));
    self.otherPlayer.volume = (float)(self.endingVolume * PLFadeGain(rest, self.fade));
    if (rest <= 0 && self.otherPlayer.currentItem) [self.otherPlayer replaceCurrentItemWithPlayerItem:nil];
    if (rest <= 0 && played >= self.fade) [self endFade];
}

/// The present song is heard in full, and the one before it no more.
- (void)endFade {
    if (self.fade <= 0) return;
    self.fade = 0;
    [self.fadeTimer invalidate];
    self.fadeTimer = nil;
    [self.otherPlayer replaceCurrentItemWithPlayerItem:nil];
    [self setVolumes];
}

#pragma mark - What comes next

/// Asks for the next song's address while this one plays.
- (void)prepareNext {
    self.preparedNext = YES;
    PLSong *next = self.queue.upcomingItems.firstObject;
    // A refusal will show when it is that song's turn.
    if (next.videoID && ![[PLStore shared] isOnPhone:next]) PLLoadStream(next.videoID, ^(PLStream *stream, NSError *error) {});
}

/// The last song has begun: puts more behind it, so that the user sees what comes and the music goes on. After a song from
/// YouTube these are similar ones, otherwise any from this phone.
- (void)extendQueue {
    PLSong *song = self.song;
    if (!self.keepsPlaying || self.queue.upcomingItems.count || self.queue.repeat != PLRepeatOff || self.sleepsAfterSong) return;
    if (!song.videoID) {
        NSArray *songs = PLRandomSongs([PLStore shared].phoneSongs, song, MoreSongs);
        if (songs.count) [self addToEnd:songs];
        return;
    }
    NSUInteger turn = self.turn;
    PLSend(YTRadioRequest(song.videoID), ^(NSData *data, NSError *error) {
        YTMusicPage *page = data ? YTMusicPageFromReply(data, &error) : nil;
        if (turn != self.turn || self.queue.upcomingItems.count) return;
        NSMutableArray *songs = [NSMutableArray array];
        for (PLSong *similar in page.songs) {
            if (![similar isEqual:song] && songs.count < MoreSongs) [songs addObject:similar];
        }
        PLLog(@"%lu similar songs%@", (unsigned long)songs.count, error ? [@": " stringByAppendingString:PLDescribe(error)] : @"");
        if (songs.count) [self addToEnd:songs];
    });
}

/// Every five seconds.
- (void)checkClock {
    if (self.sleepDate && self.sleepDate.timeIntervalSinceNow <= 0) {
        self.sleepDate = nil;
        if (self.isPlaying) [self pause];
    }
    if (!self.isPlaying || !self.isOpen || -self.lastProgress.timeIntervalSinceNow < Patience) return;
    [self recoverWithText:[NSString stringWithFormat:@"stood still for %.0f seconds", Patience]];
}

#pragma mark - Ends and failures

- (void)noteResult:(NSString *)result {
    PLSong *song = self.song;
    AVPlayerItemAccessLogEvent *log = self.player.currentItem.accessLog.events.lastObject;
    NSString *stream = log ? [NSString stringWithFormat:@", %.0f kbps, %ld stalls", log.indicatedBitrate / 1000, (long)log.numberOfStalls] : @"";
    PLLog(@"%@ \"%@\": %@ at %@ of %@ (%@%@%@)", song.songID, song.title, result, PLTimeText(self.position), PLTimeText(self.duration),
          [(self.source ?: @"not opened") stringByAppendingFormat:@", %@", self.quality ?: @"unknown quality"], stream, self.wasInBackground ? @", in the background" : @"");
}

- (void)songDidFinish:(NSString *)result {
    [self noteResult:result];
    self.failures = 0;
    PLStore *store = [PLStore shared];
    [store.library setSong:self.song inList:PLListRecent to:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:PLStoreDidChange object:store];
}

- (void)itemDidEnd:(NSNotification *)notification {
    if (notification.object != self.player.currentItem) return;
    [self songDidFinish:@"played to the end"];
    if (self.sleepsAfterSong) {
        self.sleepsAfterSong = NO;
        self.isPlaying = NO;
    }
    [self.queue advance];
    [self beginSongAt:0];
}

- (void)itemDidStop:(NSNotification *)notification {
    if (notification.object != self.player.currentItem) return;
    [self recoverWithText:PLDescribe(notification.userInfo[AVPlayerItemFailedToPlayToEndTimeErrorKey])];
}

- (void)itemDidLogError:(NSNotification *)notification {
    if (notification.object != self.player.currentItem) return;
    AVPlayerItemErrorLogEvent *event = self.player.currentItem.errorLog.events.lastObject;
    PLLog(@"Stream error %ld (%@)", (long)event.errorStatusCode, event.errorDomain);
}

/// Addresses expire, and YouTube may refuse them earlier. A song that was playing gets a new one and goes on in place.
- (void)recoverWithText:(NSString *)text {
    if (self.fallback && self.position <= self.startPosition) {
        NSURL *fallback = self.fallback;
        self.fallback = nil;
        PLLog(@"Sound only did not open: %@. Trying the playlist with picture", text);
        return [self openURL:fallback source:@"with picture"];
    }
    BOOL wasPlaying = self.position > 1 && !self.startPosition;
    PLSong *song = self.song;
    if (!wasPlaying || self.reloads >= MaxReloads || !song.videoID || [[PLStore shared] isOnPhone:song]) return [self failWithText:text];
    [self noteResult:[NSString stringWithFormat:@"%@, getting a new address", text]];
    double position = self.position;
    NSUInteger reloads = self.reloads + 1;
    PLForgetStream(song.videoID);
    [self beginSongAt:position];
    self.reloads = reloads;
}

/// Every song from YouTube would be refused now. Goes on with the next one that is on this phone, if there is one.
- (void)goOnWithoutYouTube {
    NSArray<PLSong *> *songs = self.queue.upcomingItems;
    NSUInteger next = [songs indexOfObjectPassingTest:^BOOL(PLSong *song, NSUInteger i, BOOL *stop) { return [[PLStore shared] localURLOfSong:song] != nil; }];
    self.failures = 0;
    self.problem = next == NSNotFound ? @"YouTube wants a login now (its robot check). Try again later. Songs on this phone still play."
                                      : @"YouTube wants a login now (its robot check). Going on with songs on this phone.";
    [[NSNotificationCenter defaultCenter] postNotificationName:PLPlayerDidSkip object:self];
    if (next == NSNotFound) {
        self.isPlaying = NO;
    } else {
        [self.queue skipToUpcomingAt:next];
    }
    [self beginSongAt:0];
}

- (void)failWithText:(NSString *)text {
    [self noteResult:text];
    if (self.song.videoID && ![[PLStore shared] isOnPhone:self.song] && PLYouTubeIsRefusing()) return [self goOnWithoutYouTube];
    self.problem = [NSString stringWithFormat:@"%@ was skipped: %@", self.song.title, text];
    PLForgetStream(self.song.videoID);
    if (++self.failures >= MaxFailures) {
        self.problem = [NSString stringWithFormat:@"Stopped after %lu songs that did not play: %@", (unsigned long)MaxFailures, text];
        self.isPlaying = NO;
        self.failures = 0;
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:PLPlayerDidSkip object:self];
    if (self.isPlaying) {
        [self.queue skipToNext];
        [self beginSongAt:0];
    } else {
        [self beginSongAt:0]; // Stays at this song, so that "play" tries it again.
    }
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    // AVFoundation may report changes on a background thread.
    AVPlayerItem *item = [(AVPlayer *)object currentItem];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!item || item != self.player.currentItem) return;
        if (item.status == AVPlayerItemStatusReadyToPlay) [self itemIsReady];
        if (item.status == AVPlayerItemStatusFailed) [self recoverWithText:PLDescribe(item.error)];
    });
}

- (void)audioWasInterrupted:(NSNotification *)notification {
    BOOL ended = [notification.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue] == AVAudioSessionInterruptionTypeEnded;
    NSUInteger options = [notification.userInfo[AVAudioSessionInterruptionOptionKey] unsignedIntegerValue];
    if (!ended && self.isPlaying) {
        [self setPlaying:NO];
        self.pausedByInterruption = YES;
    } else if (ended && self.pausedByInterruption && (options & AVAudioSessionInterruptionOptionShouldResume)) {
        [self setPlaying:YES];
    }
}

- (void)audioRouteDidChange:(NSNotification *)notification {
    NSUInteger reason = [notification.userInfo[AVAudioSessionRouteChangeReasonKey] unsignedIntegerValue];
    // Headphones pulled out: be silent instead of going on through the speaker.
    if (reason == AVAudioSessionRouteChangeReasonOldDeviceUnavailable && self.isPlaying) [self setPlaying:NO];
}

/// Rare: iOS restarted its sound system, and everything opened before is useless.
- (void)soundSystemWasReset {
    PLLog(@"The sound system was reset");
    self.isPlaying = NO;
    if (self.song) [self beginSongAt:self.position];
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

#pragma mark - Lock screen

- (void)addRemoteCommands {
    __weak typeof(self) weakSelf = self;
    void (^add)(MPRemoteCommand *, void (^)(MPRemoteCommandEvent *)) = ^(MPRemoteCommand *command, void (^action)(MPRemoteCommandEvent *)) {
        [command addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
            dispatch_async(dispatch_get_main_queue(), ^{ action(event); });
            return MPRemoteCommandHandlerStatusSuccess;
        }];
    };
    MPRemoteCommandCenter *center = [MPRemoteCommandCenter sharedCommandCenter];
    add(center.playCommand, ^(MPRemoteCommandEvent *event) { [weakSelf setPlaying:YES]; });
    add(center.pauseCommand, ^(MPRemoteCommandEvent *event) { [weakSelf setPlaying:NO]; });
    add(center.togglePlayPauseCommand, ^(MPRemoteCommandEvent *event) { [weakSelf toggle]; });
    add(center.nextTrackCommand, ^(MPRemoteCommandEvent *event) { [weakSelf next]; });
    add(center.previousTrackCommand, ^(MPRemoteCommandEvent *event) { [weakSelf previous]; });
    add(center.changePlaybackPositionCommand, ^(MPRemoteCommandEvent *event) {
        [weakSelf seekTo:[(MPChangePlaybackPositionCommandEvent *)event positionTime]];
    });
}

- (void)updateNowPlaying {
    PLSong *song = self.song;
    if (!song) {
        [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
        return;
    }
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    [info setValue:song.title forKey:MPMediaItemPropertyTitle];
    [info setValue:song.artist forKey:MPMediaItemPropertyArtist];
    [info setValue:song.album forKey:MPMediaItemPropertyAlbumTitle];
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(self.position);
    info[MPNowPlayingInfoPropertyPlaybackRate] = @(self.isPlaying && !self.isLoading ? 1 : 0);
    if (self.duration > 0) info[MPMediaItemPropertyPlaybackDuration] = @(self.duration);
    UIImage *cover = self.cover;
    if (cover) {
        info[MPMediaItemPropertyArtwork] = [[MPMediaItemArtwork alloc] initWithBoundsSize:cover.size
                                                                           requestHandler:^UIImage *(CGSize size) { return cover; }];
    }
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
}

#pragma mark - Keeping the queue

static NSURL *QueueFile(void) {
    return [[[PLStore shared] folderNamed:@"Library"] URLByAppendingPathComponent:@"queue.json"];
}

- (void)keepQueue {
    PLSong *song = self.song;
    NSArray *songs = song ? [@[ song ] arrayByAddingObjectsFromArray:self.queue.upcomingItems] : @[];
    if (songs.count > 500) songs = [songs subarrayWithRange:NSMakeRange(0, 500)];
    NSDictionary *kept = @{ @"songs" : [songs valueForKey:@"dictionary"], @"position" : @(self.position) };
    [[NSJSONSerialization dataWithJSONObject:kept options:0 error:NULL] writeToURL:QueueFile() atomically:YES];
}

- (void)restoreQueue {
    NSData *data = [NSData dataWithContentsOfURL:QueueFile()];
    NSDictionary *kept = data ? YTJSONObject(data, NULL) : nil;
    NSMutableArray *songs = [NSMutableArray array];
    for (id item in YTValueAt(kept, @"songs", [NSArray class])) {
        PLSong *song = [PLSong songWithDictionary:item];
        if (song) [songs addObject:song];
    }
    if (!songs.count || self.song) return;
    self.queue = [[PLQueue alloc] initWithItems:songs startingAt:0 shuffled:NO];
    [self beginSongAt:[YTValueAt(kept, @"position", [NSNumber class]) doubleValue]];
}

#if PL_DEMO
- (void)pretendToPlay:(NSArray<PLSong *> *)songs at:(double)position {
    self.queue = [[PLQueue alloc] initWithItems:songs startingAt:1 shuffled:NO];
    self.pretendedDuration = self.song.duration;
    self.quality = PLQualityText('flac', 0, 44100, 16);
    self.position = position;
    self.isPlaying = YES;
    self.isOpen = NO;
    [self changed];
}

- (BOOL)isFading {
    return self.fade > 0 && self.player.rate > 0 && self.otherPlayer.rate > 0;
}

- (void)stopPretending {
    self.pretendedDuration = 0;
}
#endif

@end
