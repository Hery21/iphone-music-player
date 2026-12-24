#import "PLQueue.h"

// `_items` only grows. `_natural` and `_order` hold places in it, so that an item that is there twice stays two.

@interface PLQueue ()
@property (nonatomic, strong) NSMutableArray *items;
@property (nonatomic, strong) NSMutableArray *natural;
@property (nonatomic, strong) NSMutableArray *order;
@end

static void Shuffle(NSMutableArray *array) {
    for (NSUInteger i = [array count]; i > 1; i--) {
        [array exchangeObjectAtIndex:i - 1 withObjectAtIndex:arc4random_uniform((uint32_t)i)];
    }
}

@implementation PLQueue
@synthesize items = _items;
@synthesize natural = _natural;
@synthesize order = _order;
@synthesize repeat = _repeat;

- (instancetype)initWithItems:(NSArray *)items startingAt:(NSUInteger)index shuffled:(BOOL)shuffled {
    self = [super init];
    if (!self) return nil;
    self.items = [NSMutableArray arrayWithArray:items];
    self.natural = [NSMutableArray array];
    for (NSUInteger i = 0; i < [items count]; i++) [self.natural addObject:[NSNumber numberWithUnsignedInteger:i]];
    self.order = [NSMutableArray arrayWithArray:self.natural];
    _position = index < [items count] ? index : 0;
    self.shuffled = shuffled;
    return self;
}

- (id)itemAt:(NSUInteger)position {
    if (position >= [self.order count]) return nil;
    return [self.items objectAtIndex:[[self.order objectAtIndex:position] unsignedIntegerValue]];
}

- (id)currentItem {
    return [self itemAt:_position];
}

- (NSArray *)upcomingItems {
    NSMutableArray *upcoming = [NSMutableArray array];
    for (NSUInteger i = _position + 1; i < [self.order count]; i++) [upcoming addObject:[self itemAt:i]];
    return upcoming;
}

- (BOOL)shuffled {
    return _shuffled;
}

- (void)setShuffled:(BOOL)shuffled {
    if (shuffled == _shuffled) return;
    _shuffled = shuffled;
    BOOL ended = _position >= [self.order count];
    NSNumber *current = ended ? nil : [self.order objectAtIndex:_position];
    NSMutableArray *order = [NSMutableArray arrayWithArray:self.natural];
    if (shuffled) {
        if (current) [order removeObject:current];
        Shuffle(order);
        if (current) [order insertObject:current atIndex:0];
    }
    if (current) _position = [order indexOfObject:current];
    self.order = order;
}

- (id)advance {
    if (_repeat == PLRepeatOne && [self currentItem]) return [self currentItem];
    return [self skipToNext];
}

- (id)skipToNext {
    NSUInteger count = [self.order count];
    if (_position < count) _position++;
    if (_position < count || _repeat != PLRepeatAll || count == 0) return [self currentItem];
    if (_shuffled) {
        // A new round has a new order, but never the same song twice in a row.
        NSNumber *last = [self.order lastObject];
        Shuffle(self.order);
        if (count > 1 && [[self.order objectAtIndex:0] isEqual:last]) [self.order exchangeObjectAtIndex:0 withObjectAtIndex:count - 1];
    }
    _position = 0;
    return [self currentItem];
}

- (id)skipToPrevious {
    if (_position > 0) {
        _position--;
    } else if (_repeat == PLRepeatAll && [self.order count]) {
        _position = [self.order count] - 1;
    }
    return [self currentItem];
}

- (id)skipToUpcomingAt:(NSUInteger)index {
    if (index < [[self upcomingItems] count]) _position += index + 1;
    return [self currentItem];
}

- (NSNumber *)addItem:(id)item {
    [self.items addObject:item];
    return [NSNumber numberWithUnsignedInteger:[self.items count] - 1];
}

- (void)playNext:(id)item {
    NSNumber *added = [self addItem:item];
    BOOL ended = _position >= [self.order count];
    NSUInteger natural = ended ? [self.natural count] : [self.natural indexOfObject:[self.order objectAtIndex:_position]] + 1;
    [self.natural insertObject:added atIndex:natural];
    [self.order insertObject:added atIndex:ended ? _position : _position + 1];
}

- (void)addToEnd:(id)item {
    NSNumber *added = [self addItem:item];
    [self.natural addObject:added];
    [self.order addObject:added];
}

- (void)removeUpcomingAt:(NSUInteger)index {
    if (index >= [[self upcomingItems] count]) return;
    [self.natural removeObject:[self.order objectAtIndex:_position + 1 + index]];
    [self.order removeObjectAtIndex:_position + 1 + index];
}

- (void)moveUpcomingFrom:(NSUInteger)from to:(NSUInteger)to {
    NSUInteger count = [[self upcomingItems] count];
    if (from >= count || to >= count) return;
    NSNumber *moved = [NSNumber numberWithUnsignedInteger:[[self.order objectAtIndex:_position + 1 + from] unsignedIntegerValue]];
    [self.order removeObjectAtIndex:_position + 1 + from];
    [self.order insertObject:moved atIndex:_position + 1 + to];
    // Moved by hand, that is the queue's own order from now on, unless it is a random one.
    if (!_shuffled) self.natural = [NSMutableArray arrayWithArray:self.order];
}

@end
