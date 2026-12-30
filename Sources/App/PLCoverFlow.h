#import <UIKit/UIKit.h>

@class PLPalette;
@class PLRow;

/// Albums as a row of covers to leaf through. The one in the middle faces the user.
@interface PLCoverFlow : UIView
- (instancetype)initWithPalette:(PLPalette *)palette color:(UIColor *)color;
- (void)showRows:(NSArray<PLRow *> *)rows selected:(NSInteger)selected;
/// Glides to a cover, for the wheel.
- (void)moveTo:(NSInteger)index;
/// The user's finger brought another cover to the middle.
@property (nonatomic, copy) void (^onSelect)(NSInteger index);
/// The cover in the middle was tapped.
@property (nonatomic, copy) void (^onPick)(NSInteger index);
@end
