#import <Foundation/Foundation.h>

typedef enum { PLRepeatOff, PLRepeatAll, PLRepeatOne } PLRepeat;

/// The songs that play one after the other, in their own or in random order. It holds objects of any kind,
/// and the same one may be in it more than once.
@interface PLQueue : NSObject {
  @private
    NSMutableArray *_items;
    NSMutableArray *_natural;
    NSMutableArray *_order;
    NSUInteger _position;
    BOOL _shuffled;
    PLRepeat _repeat;
}

/// `index` is the item to begin with. If shuffled, all others follow it in random order.
- (instancetype)initWithItems:(NSArray *)items startingAt:(NSUInteger)index shuffled:(BOOL)shuffled;

/// Nil only if the queue is empty or has ended.
- (id)currentItem;
/// What comes after the current item, without repeating.
- (NSArray *)upcomingItems;

/// Turning it off puts the items back in their own order. The current item stays in both cases.
@property (nonatomic) BOOL shuffled;
@property (nonatomic) PLRepeat repeat;

/// Goes on after an item has played to its end. Returns the new current item, or nil at the end of the queue.
- (id)advance;
/// The user's "next". It leaves an item that is set to repeat.
- (id)skipToNext;
/// The user's "previous". Stays at the first item, unless the whole queue repeats.
- (id)skipToPrevious;
/// Jumps to an item of `upcomingItems`.
- (id)skipToUpcomingAt:(NSUInteger)index;

- (void)playNext:(id)item;
- (void)addToEnd:(id)item;
- (void)removeUpcomingAt:(NSUInteger)index;
/// Both places are in `upcomingItems`.
- (void)moveUpcomingFrom:(NSUInteger)from to:(NSUInteger)to;

@end
