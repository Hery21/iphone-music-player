#import "PLDrawing.h"

/// Five faders for the equalizer. All looks use it, in their colours.
@interface PLEqualizerView : UIView
- (void)showPalette:(PLPalette *)palette;
/// Follows the player's gains.
- (void)update;
@end
