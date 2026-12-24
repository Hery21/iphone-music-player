#import <UIKit/UIKit.h>

UIColor *PLHex(uint32_t rgb);

/// The colours of one look, dark or light.
@interface PLPalette : NSObject
@property (nonatomic) BOOL isLight;
@property (nonatomic, strong) UIColor *background;
@property (nonatomic, strong) UIColor *ink;
@property (nonatomic, strong) UIColor *dim;
@property (nonatomic, strong) UIColor *line;
/// What is chosen or playing, and text on it.
@property (nonatomic, strong) UIColor *accent;
@property (nonatomic, strong) UIColor *accentInk;
/// Tape: keys, their lower edge, the lyrics' paper and the marker on it. Wheel: `key` is the wheel, `edge` the frame
/// of its screen, `paper` the screen itself.
@property (nonatomic, strong) UIColor *key;
@property (nonatomic, strong) UIColor *edge;
@property (nonatomic, strong) UIColor *paper;
@property (nonatomic, strong) UIColor *marker;
+ (PLPalette *)tape:(BOOL)isLight;
+ (PLPalette *)wheel:(BOOL)isLight;
@end

typedef NS_ENUM(NSInteger, PLWeight) { PLWeightMedium, PLWeightSemiBold, PLWeightBold };

UIFont *PLTapeFont(CGFloat size, PLWeight weight);
UIFont *PLWheelFont(CGFloat size, PLWeight weight);
/// Handwriting, on cassettes and the lyrics' paper.
UIFont *PLHandFont(CGFloat size);

/// An icon that takes the tint colour of its view.
UIImage *PLIcon(NSString *name, CGFloat size);

/// The three colours of a cassette's stripes.
NSArray<UIColor *> *PLTapeColors(NSUInteger number);
UIImage *PLStripes(NSUInteger number, CGFloat size);
/// Stands for a missing cover in the Wheel look.
UIImage *PLSunset(NSUInteger number, CGFloat size);

UILabel *PLLabel(UIFont *font, UIColor *color);
UIButton *PLIconButton(NSString *icon, CGFloat size, NSString *label, id target, SEL action);

/// Shows where the song is, and lets the user move it.
@interface PLSeekBar : UIControl
- (instancetype)initWithPalette:(PLPalette *)palette font:(UIFont *)font;
/// Follows the player, unless a finger is on it.
- (void)update;
@end

/// A cassette whose reels turn and fill as the song plays.
@interface PLCassette : UIView
@property (nonatomic) NSUInteger colors;
@property (nonatomic, copy) NSString *title;
/// At the right of the label.
@property (nonatomic, copy) NSString *side;
/// From 0 to 1.
@property (nonatomic) double progress;
@property (nonatomic) BOOL isTurning;
@end

/// The words of the song, following it.
@interface PLLyricsView : UITableView
- (instancetype)initWithPalette:(PLPalette *)palette onPaper:(BOOL)onPaper;
/// PLLyricLine objects, or none and a text to show instead.
- (void)showLines:(NSArray *)lines note:(NSString *)note;
- (void)update;
/// Scrolls by some lines, for the wheel.
- (void)scrollLines:(NSInteger)lines;
@end
