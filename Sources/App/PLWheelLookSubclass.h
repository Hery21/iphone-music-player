#import <MediaPlayer/MediaPlayer.h>

#import "PLWheelLook.h"

/// What the looks with a wheel share. Only for PLWheelLook and its subclasses.

typedef NS_ENUM(NSInteger, PLWheelKey) { PLWheelMenu, PLWheelPrevious, PLWheelNext, PLWheelPlay, PLWheelCentre };

@interface PLWheelView : UIView
- (instancetype)initWithPalette:(PLPalette *)palette;
@property (nonatomic, copy) void (^onTurn)(NSInteger steps);
@property (nonatomic, copy) void (^onPress)(PLWheelKey key);
/// Returns whether holding this key does anything. If not, it counts as pressed when the finger is lifted.
@property (nonatomic, copy) BOOL (^onHold)(PLWheelKey key);
@property (nonatomic) BOOL showsPause;
@end

@interface PLWheelLook ()
/// The player's screen. Everything but the wheel is in it.
@property (nonatomic, strong) UIView *display;
@property (nonatomic, strong) PLWheelView *wheel;

@property (nonatomic, strong) UIView *list;
@property (nonatomic, strong) UIView *tabs;
@property (nonatomic, copy) NSArray<UIButton *> *tabButtons;
@property (nonatomic, strong) UIView *header;
@property (nonatomic, strong) UIButton *headerBack;
@property (nonatomic, strong) UIImageView *headerCover;
@property (nonatomic, strong) UILabel *headerTitle;
@property (nonatomic, strong) UILabel *headerDetail;
@property (nonatomic, strong) UIButton *headerShuffle;
@property (nonatomic, strong) UIView *headerLine;
@property (nonatomic, strong) UIView *searchBox;
@property (nonatomic, strong) PLFilterBar *filters;
@property (nonatomic, strong) UIButton *strip;

@property (nonatomic, strong) UIView *playing;
@property (nonatomic, strong) UIImageView *cover;
@property (nonatomic, strong) UILabel *songTitle;
@property (nonatomic, strong) UILabel *songArtist;
@property (nonatomic, strong) UILabel *songAlbum;
@property (nonatomic, strong) PLSeekBar *seekBar;
@property (nonatomic, copy) NSArray<UIButton *> *playingKeys;

@property (nonatomic, strong) UIView *words;
@property (nonatomic, strong) UILabel *wordsTitle;
@property (nonatomic, strong) UIButton *wordsClose;
@property (nonatomic, strong) PLLyricsView *lyricsView;

/// The only way for an app to change the phone's volume is iOS's own slider.
@property (nonatomic, strong) MPVolumeView *volumeView;

// For subclasses to override.

/// Puts the screen and the wheel in their places.
- (void)placeParts;
/// The part of the screen for lists, the song and the lyrics.
- (CGRect)contentRect;
- (void)layoutPage;
- (void)showBars;
/// Menu was pressed on the first page of a tab.
- (void)leaveTab;
- (BOOL)showsIcons;
@end

