#import <UIKit/UIKit.h>

#import "PLDrawing.h"
#import "PLPage.h"

typedef NS_ENUM(NSInteger, PLScreen) { PLScreenPage, PLScreenNowPlaying, PLScreenLyrics };

/// What a look shows and can ask for. The root view controller keeps all of it, so that a new look can go on in the
/// same place.
@protocol PLHost <NSObject>
@property (nonatomic, readonly) PLPage *page;
@property (nonatomic, readonly) NSInteger tab;
@property (nonatomic, readonly) BOOL canGoBack;
@property (nonatomic) PLScreen screen;
/// PLLyricLine objects of the present song. Empty, with a note, while loading or if there are none.
@property (nonatomic, readonly) NSArray *lyrics;
@property (nonatomic, readonly) NSString *lyricsNote;
- (void)selectTab:(NSInteger)tab;
- (void)goBack;
/// Closes what `showSheet:` shows.
- (void)closeSheet;
/// The page that leads to all tabs, for a look that has none.
- (void)openMenu;
@property (nonatomic, readonly) BOOL isAtMenu;
- (void)openQueue;
/// What plays next, for a list beside the song.
- (PLPage *)upNextPage;
- (void)toggleFavourite;
- (BOOL)isFavourite;
- (void)say:(NSString *)text;
@end

/// The names and icons of the tabs.
extern NSString *const PLTabNames[4];
extern NSString *const PLTabIcons[4];

/// One of the app's two faces. It draws what the host has and passes on what the user does, and decides nothing about
/// music. The methods below are for subclasses to override, and call super.
@interface PLLook : UIViewController <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>

- (instancetype)initWithHost:(id<PLHost>)host palette:(PLPalette *)palette;
@property (nonatomic, weak, readonly) id<PLHost> host;
@property (nonatomic, strong, readonly) PLPalette *palette;
/// Where the status bar or the notch ends, and how much the line at the bottom of newer phones takes.
- (CGFloat)topInset;
- (CGFloat)bottomInset;
/// The rows of the page.
@property (nonatomic, strong, readonly) UITableView *table;
@property (nonatomic, strong, readonly) UITextField *searchField;

/// Another page is there. `direction` is 1 for a page further in, -1 for back, 0 for another tab.
- (void)showPageFrom:(NSInteger)direction;
/// The page's rows changed.
- (void)pageDidChange;
/// Page, now playing or lyrics.
- (void)showScreenAnimated:(BOOL)animated;
/// Another song, queue, or playing and pausing.
- (void)playerDidChange;
/// The song went on.
- (void)playerDidMove;
- (void)lyricsDidChange;

/// Whether options come over the page, and shows them so. Nil closes them. A look with a wheel goes to a page instead.
- (BOOL)showsSheets;
- (void)showSheet:(PLPage *)page;

/// Whether the page is a row of covers, and puts it where the list would be. Call it after the list has its place.
- (BOOL)showsCovers;
- (void)placeCovers;
- (void)moveCoversTo:(NSInteger)index;
/// The colour behind the list.
- (UIColor *)pageColor;

- (UITableViewCell *)cellForRow:(PLRow *)row at:(NSInteger)index;
- (CGFloat)heightOfRow:(PLRow *)row;
- (void)didPickSong;
- (NSInteger)indexOfPath:(NSIndexPath *)path;
- (NSIndexPath *)pathOfIndex:(NSInteger)index;
- (void)pickRowAt:(NSInteger)index;
- (void)holdRowAt:(NSInteger)index;
/// Keeps the place in the list in the page.
- (void)keepPlace;
/// Whether a row is the song in the player.
- (BOOL)isCurrent:(PLRow *)row;

@end

#if PL_DEMO
/// Stands for another phone's notch and bottom line.
extern UIEdgeInsets PLDemoInsets;
#endif

/// Keys for the filters of a page, in one line that can be moved sideways.
@interface PLFilterBar : UIScrollView
- (void)showPage:(PLPage *)page palette:(PLPalette *)palette font:(UIFont *)font height:(CGFloat)height corner:(CGFloat)corner;
@end
