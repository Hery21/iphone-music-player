#import <Foundation/Foundation.h>

@class PLPlayer;

/// What a Mi Band, or anything else that shows the present song and has its buttons, shows and does in this
/// app. While music plays, the title is the line being sung. While it is paused, previous and next walk
/// through the lists, and play plays the song shown. Each can be turned on in the settings.
@interface PLBandControl : NSObject

/// Calls `changed` when the texts below did.
- (instancetype)initWithPlayer:(PLPlayer*)player changed:(void (^)(void))changed;

/// To show instead of the song's title and artist. Nil to show those.
@property (nonatomic, readonly) NSString* title;
@property (nonatomic, readonly) NSString* detail;
@property (nonatomic, readonly) BOOL isChoosing;

/// Previous (-1) or next (1). NO if it is meant for the player.
- (BOOL)moveBy:(NSInteger)step;
/// Play. NO if it is meant for the player.
- (BOOL)choose;

@end
