#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

@class PLSong;

/// What the looks show, without a word about how it looks. Each look draws every kind of row and page.

typedef NS_ENUM(NSInteger, PLRowKind) {
    PLRowSong,
    /// A playlist or something like it. In Tape it is a cassette on a shelf.
    PLRowList,
    /// Something to do or to open, with an icon.
    PLRowAction,
    /// One of several choices, as in the settings.
    PLRowChoice,
    /// A text to read.
    PLRowNote,
    /// The faders of the equalizer.
    PLRowEqualizer,
};

@interface PLRow : NSObject
@property (nonatomic) PLRowKind kind;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *detail;
/// Short, at the right: a length or a number.
@property (nonatomic, copy) NSString *value;
@property (nonatomic, copy) NSString *icon;
/// The song, or one whose cover stands for a list.
@property (nonatomic, strong) PLSong *song;
/// A picture on the internet, for rows without a song.
@property (nonatomic, copy) NSString *imageURL;
/// Chooses the colours of the row's cassette. The same thing always has the same ones.
@property (nonatomic) NSUInteger colors;

@property (nonatomic, copy) NSArray<NSString *> *choices;
@property (nonatomic) NSInteger choice;
@property (nonatomic, copy) void (^choose)(NSInteger choice);

/// Leads to another page.
@property (nonatomic) BOOL opens;

/// Nil for rows that do nothing.
@property (nonatomic, copy) void (^action)(void);
/// When the row is held.
@property (nonatomic, copy) void (^holdAction)(void);
/// A small button at the right, instead of `value`.
@property (nonatomic, copy) NSString *buttonIcon;
@property (nonatomic, copy) NSString *buttonLabel;
@property (nonatomic, copy) void (^buttonAction)(void);

+ (PLRow *)rowOfKind:(PLRowKind)kind title:(NSString *)title;
+ (PLRow *)noteWithText:(NSString *)text;
+ (PLRow *)actionWithTitle:(NSString *)title icon:(NSString *)icon action:(void (^)(void))action;
@end

typedef NS_ENUM(NSInteger, PLPageKind) {
    /// A title and rows.
    PLPagePlain,
    /// An open playlist, album or artist, with a picture and keys to play it.
    PLPageOpen,
    /// A field to type in, and what was found.
    PLPageSearch,
    /// Its rows are albums, shown as a row of covers.
    PLPageCovers,
};

/// Sent with a page as its object when its rows changed.
extern NSNotificationName const PLPageDidChange;

@interface PLPage : NSObject
@property (nonatomic) PLPageKind kind;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *detail;
@property (nonatomic, copy) NSArray<PLRow *> *rows;

/// The picture of an open page: a song's cover, or one from the internet.
@property (nonatomic, strong) PLSong *coverSong;
@property (nonatomic, copy) NSString *imageURL;
@property (nonatomic) NSUInteger colors;
/// Nil if there is nothing to play.
@property (nonatomic, copy) void (^play)(void);
@property (nonatomic, copy) void (^shuffle)(void);

@property (nonatomic, copy) NSArray<NSString *> *filters;
@property (nonatomic) NSInteger filter;
@property (nonatomic, copy) void (^changeFilter)(NSInteger filter);

@property (nonatomic, copy) NSString *query;
/// `done` is NO while the user is still typing.
@property (nonatomic, copy) void (^changeQuery)(NSString *query, BOOL done);

/// Letters to jump to, and the row where each begins. Nil for short lists.
@property (nonatomic, copy) NSArray<NSString *> *letters;
@property (nonatomic, copy) NSArray<NSNumber *> *letterRows;

/// Makes the rows again. Called when songs, lists or downloads changed.
@property (nonatomic, copy) void (^reload)(PLPage *page);
/// Called when the end of the list is in sight.
@property (nonatomic, copy) void (^loadMore)(PLPage *page);

/// What can be done with something. A look may show it over the present page instead of going to it.
@property (nonatomic) BOOL isOptions;

/// Changes with the song that plays.
@property (nonatomic) BOOL followsPlayer;

/// Where the user is on the page, so that it stays when the look changes or when coming back.
@property (nonatomic) CGFloat scrollFraction;
@property (nonatomic) NSInteger selectedRow;

/// Tells which request the rows belong to, so that a late answer to an earlier one is ignored.
@property (nonatomic, strong) id token;

/// Tells the look that rows or anything else changed.
- (void)changed;
@end
