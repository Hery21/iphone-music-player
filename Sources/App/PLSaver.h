#import <Foundation/Foundation.h>

@class PLSong;

/// Saves songs from YouTube Music on the phone, one at a time. Sends PLStoreDidChange when something changes.
@interface PLSaver : NSObject

+ (PLSaver *)shared;

/// Songs that are on the phone already are left out.
- (void)saveSongs:(NSArray<PLSong *> *)songs;
- (void)cancel;

- (BOOL)isWaiting:(PLSong *)song;
@property (nonatomic, readonly) NSUInteger waitingCount;
/// The song being saved, and how much of it is there, from 0 to 1.
@property (nonatomic, readonly) PLSong *song;
@property (nonatomic, readonly) double progress;
/// Why the last song could not be saved. Nil if it could.
@property (nonatomic, readonly) NSString *problem;

@end
