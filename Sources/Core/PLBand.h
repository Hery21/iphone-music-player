#import <Foundation/Foundation.h>

@class PLGroup;

// What a wristband shows and does. It has one line for the song's title, and the buttons previous, play and
// next.

/// Lists of songs to walk through with those buttons, one title at a time.
@interface PLBandMenu : NSObject {
@private
    NSArray* _lists;
    NSUInteger _listIndex;
    NSUInteger _place;
    BOOL _isOpen;
}

/// PLGroup objects. Empty ones are left out. Nil if none is left.
- (instancetype)initWithLists:(NSArray*)lists;

- (NSString*)title;
- (NSString*)detail;
/// Goes round at both ends. Before a list's first song is the way back to the lists.
- (void)moveBy:(NSInteger)step;
/// Opens the list, or goes back to the lists. YES if a song was chosen: `songIndex` in `list`.
- (BOOL)choose;
- (PLGroup*)list;
- (NSUInteger)songIndex;

@end

/// The words sung at `time`, of PLLyricLine objects. Long lines come in pieces, one after the other.
/// Nil while there are none, and for lyrics without times.
NSString* PLBandLyrics(NSArray* lines, double time);
