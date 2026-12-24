#import <Foundation/Foundation.h>

/// A song, wherever it comes from, and how playing it went.
@interface PLTrack : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
/// A song on the phone. Otherwise nil.
@property (nonatomic, strong) NSURL *fileURL;
/// A song on YouTube Music. Otherwise nil.
@property (nonatomic, copy) NSString *videoID;
/// Nil until the song is played.
@property (nonatomic, copy) NSString *result;
@end

/// Plays a list of songs one after the other, also while the phone is locked.
@interface PLPlayer : NSObject
/// Called on the main queue when anything below changes, and twice a second while playing.
@property (nonatomic, copy) void (^onChange)(void);
@property (nonatomic, readonly) PLTrack *track;
@property (nonatomic, readonly) BOOL wantsToPlay;
@property (nonatomic, readonly) double position;
/// 0 if not known.
@property (nonatomic, readonly) double duration;

- (void)playTracks:(NSArray<PLTrack *> *)tracks;
- (void)togglePlaying;
- (void)playNext;
@end
