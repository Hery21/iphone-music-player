#import "PLQueue.h"
#import "YTTest.h"

static PLQueue *Queue(NSUInteger start, BOOL shuffled) {
    return [[PLQueue alloc] initWithItems:@[ @"a", @"b", @"c", @"d" ] startingAt:start shuffled:shuffled];
}

static NSString *Upcoming(PLQueue *queue) {
    return [[queue upcomingItems] componentsJoinedByString:@""];
}

static NSArray *Sorted(NSArray *items) {
    return [items sortedArrayUsingSelector:@selector(compare:)];
}

static void PlaysInOrderAndEnds(void) {
    PLQueue *queue = Queue(1, NO);
    YTAssertEqual([queue currentItem], @"b");
    YTAssertEqual(Upcoming(queue), @"cd");
    YTAssertEqual([queue advance], @"c");
    YTAssertEqual([queue advance], @"d");
    YTAssertEqual([queue advance], nil);
    YTAssertEqual([queue advance], nil);
    YTAssertEqual(Upcoming(queue), @"");
    YTAssertEqual([queue skipToPrevious], @"d");
}

static void Repeats(void) {
    PLQueue *queue = Queue(3, NO);
    [queue setRepeat:PLRepeatOne];
    YTAssertEqual([queue advance], @"d");
    YTAssertEqual([queue skipToNext], nil);
    queue = Queue(3, NO);
    [queue setRepeat:PLRepeatAll];
    YTAssertEqual([queue advance], @"a");
    YTAssertEqual([queue skipToPrevious], @"d");
}

static void StaysAtTheFirstSong(void) {
    YTAssertEqual([Queue(0, NO) skipToPrevious], @"a");
}

static void ShufflesTheOthersBehindTheCurrentSong(void) {
    NSArray *others = @[ @"a", @"b", @"d" ], *all = @[ @"a", @"b", @"c", @"d" ];
    BOOL differs = NO;
    for (int i = 0; i < 50; i++) {
        PLQueue *queue = Queue(2, YES);
        YTAssertEqual([queue currentItem], @"c");
        YTAssertEqual(Sorted([queue upcomingItems]), others);
        if (![[queue upcomingItems] isEqual:others]) differs = YES;
        [queue skipToNext];
        id current = [queue currentItem];
        [queue setShuffled:NO];
        YTAssertEqual([queue currentItem], current);
        NSUInteger place = [all indexOfObject:current];
        NSArray *rest = [all subarrayWithRange:NSMakeRange(place + 1, 3 - place)];
        YTAssertEqual([queue upcomingItems], rest);
    }
    YTAssert(differs);
}

static void NewShuffledRoundDoesNotBeginWithTheLastSong(void) {
    PLQueue *queue = Queue(0, YES);
    [queue setRepeat:PLRepeatAll];
    id last = [queue currentItem];
    for (int i = 0; i < 200; i++) {
        id next = [queue advance];
        YTAssert(next && ![next isEqual:last]);
        last = next;
    }
}

static void CanBeChanged(void) {
    PLQueue *queue = Queue(0, NO);
    [queue playNext:@"x"];
    [queue addToEnd:@"y"];
    YTAssertEqual(Upcoming(queue), @"xbcdy");
    [queue moveUpcomingFrom:0 to:2];
    YTAssertEqual(Upcoming(queue), @"bcxdy");
    [queue removeUpcomingAt:1];
    [queue removeUpcomingAt:9];
    YTAssertEqual(Upcoming(queue), @"bxdy");
    [queue setShuffled:YES];
    [queue setShuffled:NO];
    YTAssertEqual(Upcoming(queue), @"bxdy");
    YTAssertEqual([queue skipToUpcomingAt:2], @"d");
    YTAssertEqual(Upcoming(queue), @"y");
}

static void TakesTheSameSongTwice(void) {
    PLQueue *queue = [[PLQueue alloc] initWithItems:@[ @"a", @"a", @"b" ] startingAt:0 shuffled:NO];
    [queue removeUpcomingAt:0];
    YTAssertEqual([queue currentItem], @"a");
    YTAssertEqual(Upcoming(queue), @"b");
}

static void AddsAfterTheEnd(void) {
    PLQueue *queue = [[PLQueue alloc] initWithItems:@[] startingAt:0 shuffled:YES];
    YTAssertEqual([queue currentItem], nil);
    YTAssertEqual([queue skipToNext], nil);
    [queue playNext:@"a"];
    YTAssertEqual([queue currentItem], @"a");
}

void YTRunQueueTests(void) {
    PlaysInOrderAndEnds();
    Repeats();
    StaysAtTheFirstSong();
    ShufflesTheOthersBehindTheCurrentSong();
    NewShuffledRoundDoesNotBeginWithTheLastSong();
    CanBeChanged();
    TakesTheSameSongTwice();
    AddsAfterTheEnd();
}
