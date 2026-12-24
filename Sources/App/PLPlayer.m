#import "PLPlayer.h"

#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>

#import "PLReport.h"
#import "PLStreamLoader.h"
#import "YTInnerTube.h"

/// A song that stands still this long, in seconds, is given up.
static const NSTimeInterval Patience = 45;

// Undocumented, but the only way to give AVPlayer's own requests a user agent.
static NSString *const AssetHeadersKey = @"AVURLAssetHTTPHeaderFieldsKey";

@implementation PLTrack
@end

static NSString *Time(double seconds) {
    return [NSString stringWithFormat:@"%d:%02d", (int)seconds / 60, (int)seconds % 60];
}

@interface PLPlayer ()
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, copy) NSArray<PLTrack *> *tracks;
@property (nonatomic) NSUInteger index;
@property (nonatomic, readwrite) BOOL wantsToPlay;
@property (nonatomic, readwrite) double position;
/// What to try if the present stream does not open.
@property (nonatomic, strong) NSURL *fallback;
@property (nonatomic, copy) NSString *streamName;
@property (nonatomic, strong) NSDate *lastProgress;
@property (nonatomic) BOOL wasInBackground;
@property (nonatomic) UIBackgroundTaskIdentifier backgroundTask;
@end

@implementation PLPlayer

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    _player = [[AVPlayer alloc] init];
    _backgroundTask = UIBackgroundTaskInvalid;
    [_player addObserver:self forKeyPath:@"currentItem.status" options:0 context:NULL];
    __weak typeof(self) weakSelf = self;
    [_player addPeriodicTimeObserverForInterval:CMTimeMake(1, 2)
                                          queue:dispatch_get_main_queue()
                                     usingBlock:^(CMTime time) { [weakSelf timeIs:CMTimeGetSeconds(time)]; }];
    [NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer *timer) { [weakSelf checkForStandstill]; }];
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    // AVFoundation may send these on any thread.
    void (^observe)(NSNotificationName, void (^)(NSNotification *)) = ^(NSNotificationName name, void (^block)(NSNotification *)) {
        [center addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:block];
    };
    observe(AVPlayerItemDidPlayToEndTimeNotification, ^(NSNotification *notification) { [weakSelf itemDidEnd:notification]; });
    observe(AVPlayerItemFailedToPlayToEndTimeNotification, ^(NSNotification *notification) { [weakSelf itemDidStop:notification]; });
    observe(AVPlayerItemNewErrorLogEntryNotification, ^(NSNotification *notification) { [weakSelf itemDidLogError:notification]; });
    [center addObserver:self selector:@selector(audioWasInterrupted:) name:AVAudioSessionInterruptionNotification object:nil];
    [center addObserver:self selector:@selector(audioRouteDidChange:) name:AVAudioSessionRouteChangeNotification object:nil];
    [self addRemoteCommands];
    return self;
}

- (PLTrack *)track {
    return self.index < self.tracks.count ? self.tracks[self.index] : nil;
}

- (double)duration {
    double duration = CMTimeGetSeconds(self.player.currentItem.duration);
    return isfinite(duration) ? duration : 0;
}

- (void)changed {
    if (self.onChange) self.onChange();
}

#pragma mark - The list

- (void)playTracks:(NSArray<PLTrack *> *)tracks {
    NSError *error = nil;
    AVAudioSession *session = [AVAudioSession sharedInstance];
    if (![session setCategory:AVAudioSessionCategoryPlayback error:&error] || ![session setActive:YES error:&error]) {
        PLLog(@"No sound: %@", PLDescribe(error));
    }
    self.tracks = tracks;
    self.wantsToPlay = YES;
    [self playAtIndex:0];
}

- (void)playNext {
    [self playAtIndex:self.index + 1];
}

- (void)playAtIndex:(NSUInteger)index {
    [self.player replaceCurrentItemWithPlayerItem:nil];
    self.index = index;
    self.position = 0;
    self.fallback = nil;
    self.wasInBackground = NO;
    self.lastProgress = [NSDate date];
    PLTrack *track = self.track;
    if (!track) {
        PLLog(@"End of the list");
        self.wantsToPlay = NO;
        [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
        [self endBackgroundTask];
        return [self changed];
    }
    // No sound plays while a song loads, so iOS would halt the app if the phone is locked.
    [self beginBackgroundTask];
    track.result = @"Loading…";
    [self updateNowPlaying];
    [self changed];
    if (track.fileURL) return [self open:track.fileURL name:@"file on the phone"];

    PLLoadStream(track.videoID, ^(NSURL *sound, NSURL *master, NSError *error) {
        if (track != self.track) return;
        if (!master) return [self finishWithResult:[@"Refused: " stringByAppendingString:PLDescribe(error)]];
        self.fallback = sound ? master : nil;
        [self open:sound ?: master name:sound ? @"sound only" : @"with picture"];
    });
}

- (void)open:(NSURL *)url name:(NSString *)name {
    self.streamName = name;
    self.lastProgress = [NSDate date];
    NSDictionary *options = self.track.fileURL ? nil : @{ AssetHeadersKey : @{ @"User-Agent" : YTPlayerUserAgent() } };
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:options];
    [self.player replaceCurrentItemWithPlayerItem:[AVPlayerItem playerItemWithAsset:asset]];
    if (self.wantsToPlay) [self.player play];
}

/// Notes how the song went, and goes on to the next one.
- (void)finishWithResult:(NSString *)result {
    PLTrack *track = self.track;
    track.result = result;
    PLLog(@"%@ \"%@\" by %@: %@", track.videoID ? [@"YouTube " stringByAppendingString:track.videoID] : @"Phone", track.title,
          track.artist ?: @"?", result);
    [self playNext];
}

- (void)togglePlaying {
    [self setPlaying:!self.wantsToPlay];
}

- (void)setPlaying:(BOOL)playing {
    if (!self.track) return;
    self.wantsToPlay = playing;
    self.lastProgress = [NSDate date];
    if (playing) {
        [[AVAudioSession sharedInstance] setActive:YES error:NULL];
        [self.player play];
    } else {
        [self.player pause];
    }
    [self updateNowPlaying];
    [self changed];
}

#pragma mark - What happens while playing

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    // AVFoundation may report changes on a background thread.
    AVPlayerItem *item = self.player.currentItem;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!item || item != self.player.currentItem) return;
        if (item.status == AVPlayerItemStatusReadyToPlay) {
            [self endBackgroundTask];
            [self updateNowPlaying];
            [self changed];
        } else if (item.status == AVPlayerItemStatusFailed) {
            [self failWithError:item.error];
        }
    });
}

- (void)failWithError:(NSError *)error {
    NSURL *fallback = self.fallback;
    if (fallback && self.position == 0) {
        PLLog(@"Sound only did not open: %@. Trying the playlist with picture", PLDescribe(error));
        self.fallback = nil;
        return [self open:fallback name:@"with picture"];
    }
    [self finishWithResult:[NSString stringWithFormat:@"Stopped at %@: %@", Time(self.position), PLDescribe(error)]];
}

- (void)timeIs:(double)position {
    if (!self.track || !isfinite(position) || position <= self.position) return;
    self.position = position;
    self.lastProgress = [NSDate date];
    if ([UIApplication sharedApplication].applicationState == UIApplicationStateBackground) self.wasInBackground = YES;
    self.track.result = [NSString stringWithFormat:@"Playing, %@ of %@", Time(position), Time(self.duration)];
    [self changed];
}

- (void)checkForStandstill {
    if (!self.wantsToPlay || !self.track || -self.lastProgress.timeIntervalSinceNow < Patience) return;
    [self finishWithResult:[NSString stringWithFormat:@"Stood still at %@ for %.0f seconds", Time(self.position), Patience]];
}

- (void)itemDidEnd:(NSNotification *)notification {
    AVPlayerItem *item = notification.object;
    if (item != self.player.currentItem) return;
    AVPlayerItemAccessLogEvent *log = item.accessLog.events.lastObject;
    NSString *stream = log ? [NSString stringWithFormat:@", %.0f kbps, %ld stalls", log.indicatedBitrate / 1000, (long)log.numberOfStalls] : @"";
    [self finishWithResult:[NSString stringWithFormat:@"Played to the end, %@ of %@ (%@%@%@)", Time(self.position), Time(self.duration),
                                                      self.streamName, stream, self.wasInBackground ? @", in the background" : @""]];
}

- (void)itemDidStop:(NSNotification *)notification {
    if (notification.object != self.player.currentItem) return;
    [self failWithError:notification.userInfo[AVPlayerItemFailedToPlayToEndTimeErrorKey]];
}

- (void)itemDidLogError:(NSNotification *)notification {
    if (notification.object != self.player.currentItem) return;
    AVPlayerItemErrorLogEvent *event = self.player.currentItem.errorLog.events.lastObject;
    PLLog(@"Stream error %ld (%@)", (long)event.errorStatusCode, event.errorDomain);
}

- (void)audioWasInterrupted:(NSNotification *)notification {
    BOOL ended = [notification.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue] == AVAudioSessionInterruptionTypeEnded;
    NSUInteger options = [notification.userInfo[AVAudioSessionInterruptionOptionKey] unsignedIntegerValue];
    dispatch_async(dispatch_get_main_queue(), ^{
        PLLog(ended ? @"Interruption over" : @"Interrupted, by a call for example");
        if (!ended) return [self setPlaying:NO];
        if (options & AVAudioSessionInterruptionOptionShouldResume) [self setPlaying:YES];
    });
}

- (void)audioRouteDidChange:(NSNotification *)notification {
    NSUInteger reason = [notification.userInfo[AVAudioSessionRouteChangeReasonKey] unsignedIntegerValue];
    if (reason != AVAudioSessionRouteChangeReasonOldDeviceUnavailable) return;
    // Headphones pulled out: be silent instead of going on through the speaker.
    dispatch_async(dispatch_get_main_queue(), ^{ [self setPlaying:NO]; });
}

- (void)beginBackgroundTask {
    [self endBackgroundTask];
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
    void (^add)(MPRemoteCommand *, void (^)(void)) = ^(MPRemoteCommand *command, void (^action)(void)) {
        [command addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
            dispatch_async(dispatch_get_main_queue(), action);
            return MPRemoteCommandHandlerStatusSuccess;
        }];
    };
    MPRemoteCommandCenter *center = [MPRemoteCommandCenter sharedCommandCenter];
    add(center.playCommand, ^{ [weakSelf setPlaying:YES]; });
    add(center.pauseCommand, ^{ [weakSelf setPlaying:NO]; });
    add(center.togglePlayPauseCommand, ^{ [weakSelf togglePlaying]; });
    add(center.nextTrackCommand, ^{ [weakSelf playNext]; });
}

- (void)updateNowPlaying {
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    [info setValue:self.track.title forKey:MPMediaItemPropertyTitle];
    [info setValue:self.track.artist forKey:MPMediaItemPropertyArtist];
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(self.position);
    info[MPNowPlayingInfoPropertyPlaybackRate] = @(self.wantsToPlay ? 1 : 0);
    if (self.duration > 0) info[MPMediaItemPropertyPlaybackDuration] = @(self.duration);
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
}

@end
