#import "PLTapeLook.h"

/// What the Tape look is made of.

/// The height of one of the next songs.
static const CGFloat PLUpNextRow = 44;

/// Fits a text into a width by lines.
CGFloat PLHeightOfText(NSString *text, UIFont *font, CGFloat width);
UIFont *PLTapeNoteFont(void);

/// The keys of the deck, as wide and high as the view.
@interface PLPianoKeys : UIView
- (instancetype)initWithPalette:(PLPalette *)palette;
- (void)update;
@end

/// Draws any row of a page.
@interface PLTapeCell : UITableViewCell
- (void)showRow:(PLRow *)row look:(PLTapeLook *)look;
@end

/// The songs that follow, under the one that plays.
@interface PLUpNextList : UITableView
- (instancetype)initWithLook:(PLTapeLook *)look;
@property (nonatomic, weak) PLTapeLook *look;
@property (nonatomic, strong) PLPage *page;
/// Called when the user moves the list up to see more of it, or pulls it down to have the cover back.
@property (nonatomic, copy) void (^onExpand)(BOOL expand);
@end

/// What can be done with a song, on a sheet over whatever is on the screen.
@interface PLTapeSheet : UIView
- (instancetype)initWithLook:(PLTapeLook *)look;
/// Shows a page, or another one in its place. Nil makes the sheet go away.
- (void)showPage:(PLPage *)page;
@end
