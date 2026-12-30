#import <Foundation/Foundation.h>

#import "PLQueue.h"

@class PLSong;

/// Sent on the main queue when the song, the queue, or playing and pausing changed.
extern NSNotificationName const PLPlayerDidChange;
/// Sent about twice a second while playing.
extern NSNotificationName const PLPlayerDidMove;
/// Sent when a song was skipped because it cannot be played. `problem` says why.
extern NSNotificationName const PLPlayerDidSkip;

/// Plays songs one after the other, also while the phone is locked, wherever they come from.
@interface PLPlayer : NSObject

+ (PLPlayer *)shared;

@property (nonatomic, readonly) PLQueue *queue;
/// Nil if nothing was played yet, or the queue has ended.
@property (nonatomic, readonly) PLSong *song;
/// Whether the user wants to hear something. It may still be loading.
@property (nonatomic, readonly) BOOL isPlaying;
@property (nonatomic, readonly) BOOL isLoading;
@property (nonatomic, readonly) double position;
/// 0 if not known.
@property (nonatomic, readonly) double duration;
/// Such as "Lossless 16-bit/44.1 kHz". Nil until it is known.
@property (nonatomic, readonly) NSString *quality;
@property (nonatomic, readonly) NSString *problem;

- (void)playSongs:(NSArray<PLSong *> *)songs startingAt:(NSUInteger)index shuffled:(BOOL)shuffled;
- (void)toggle;
- (void)pause;
- (void)next;
/// Goes back to the beginning of the song first, if it has played for a while.
- (void)previous;
- (void)seekTo:(double)position;

- (void)toggleShuffle;
/// Off, all, one.
- (void)changeRepeat;
/// These start playing if nothing is there yet.
- (void)playNext:(NSArray<PLSong *> *)songs;
- (void)addToEnd:(NSArray<PLSong *> *)songs;
- (void)skipToUpcomingAt:(NSUInteger)index;
- (void)removeUpcomingAt:(NSUInteger)index;
- (void)moveUpcomingFrom:(NSUInteger)from to:(NSUInteger)to;

/// Goes on when the queue ends: with similar songs after one from YouTube Music, otherwise with any from this phone.
@property (nonatomic) BOOL keepsPlaying;

/// How long one song fades into the next, in seconds. 0 is off.
@property (nonatomic) double crossfade;
/// When playing stops by itself. Nil if it does not.
@property (nonatomic, strong) NSDate *sleepDate;
@property (nonatomic) BOOL sleepsAfterSong;

/// Decibels for each band. Heard in songs on this phone, not in streams.
@property (nonatomic, copy) NSArray<NSNumber *> *equalizer;

/// Remembers the queue for the next time the app is opened, and brings it back, paused.
- (void)keepQueue;
- (void)restoreQueue;

#if PL_DEMO
- (void)pretendToPlay:(NSArray<PLSong *> *)songs at:(double)position;
- (void)stopPretending;
/// Whether two songs sound together.
- (BOOL)isFading;
#endif

@end
