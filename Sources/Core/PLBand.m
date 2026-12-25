#import "PLBand.h"

#import "PLLyrics.h"
#import "PLSong.h"
#import "PLSorting.h"

/// How wide a piece may be, in Latin letters. A guess, until it was seen on the band.
static const NSUInteger PieceWidth = 24;
/// A piece that shows for less than this, in seconds, cannot be read.
static const double ShortestPiece = 1;
/// How long the last line is taken to be, in seconds.
static const double LastLine = 6;

@interface PLBandMenu ()
@property (nonatomic, copy) NSArray* lists;
@end

@implementation PLBandMenu
@synthesize lists = _lists;

- (instancetype)initWithLists:(NSArray*)lists
{
    self = [super init];
    if (!self)
        return nil;
    NSMutableArray* full = [NSMutableArray array];
    for (PLGroup* list in lists) {
        if ([list.songs count])
            [full addObject:list];
    }
    self.lists = full;
    return [full count] ? self : nil;
}

- (PLGroup*)list
{
    return [self.lists objectAtIndex:_listIndex];
}

/// In an open list, place 0 is the way back.
- (NSUInteger)songIndex
{
    return _place ? _place - 1 : 0;
}

- (NSString*)title
{
    PLGroup* list = [self list];
    if (!_isOpen)
        return list.name;
    if (_place == 0)
        return @"< Lists";
    PLSong* song = [list.songs objectAtIndex:[self songIndex]];
    return [NSString
        stringWithFormat:@"%lu/%lu %@", (unsigned long)_place, (unsigned long)[list.songs count], song.title];
}

- (NSString*)detail
{
    PLGroup* list = [self list];
    if (_isOpen)
        return _place ? [(PLSong*)[list.songs objectAtIndex:[self songIndex]] artist] : list.name;
    NSUInteger count = [list.songs count];
    return count == 1 ? @"1 song" : [NSString stringWithFormat:@"%lu songs", (unsigned long)count];
}

- (void)moveBy:(NSInteger)step
{
    NSInteger count = (NSInteger)(_isOpen ? [[self list].songs count] + 1 : [self.lists count]);
    NSInteger place = (NSInteger)(_isOpen ? _place : _listIndex);
    NSUInteger moved = (NSUInteger)(((place + step) % count + count) % count);
    if (_isOpen) {
        _place = moved;
    } else {
        _listIndex = moved;
    }
}

- (BOOL)choose
{
    if (_isOpen && _place)
        return YES;
    _isOpen = !_isOpen;
    _place = 1;
    return NO;
}

@end

/// Chinese, Japanese and Korean characters are about twice as wide.
static NSUInteger Width(NSString* text)
{
    NSUInteger width = 0;
    for (NSUInteger i = 0; i < [text length]; i++)
        width += [text characterAtIndex:i] >= 0x2E80 ? 2 : 1;
    return width;
}

/// Between words. Inside one only if it is too wide by itself, as a whole line of Chinese is.
static NSArray* Pieces(NSString* text)
{
    NSMutableArray* pieces = [NSMutableArray array];
    NSMutableString* piece = [NSMutableString string];
    for (NSString* word in [text componentsSeparatedByString:@" "]) {
        if ([piece length] && Width(piece) + 1 + Width(word) > PieceWidth) {
            [pieces addObject:[NSString stringWithString:piece]];
            [piece setString:@""];
        }
        if ([piece length])
            [piece appendString:@" "];
        for (NSUInteger i = 0; i < [word length];) {
            NSRange character = [word rangeOfComposedCharacterSequenceAtIndex:i];
            NSString* next = [word substringWithRange:character];
            if ([piece length] && Width(piece) + Width(next) > PieceWidth) {
                [pieces addObject:[NSString stringWithString:piece]];
                [piece setString:@""];
            }
            [piece appendString:next];
            i = NSMaxRange(character);
        }
    }
    if ([piece length])
        [pieces addObject:[NSString stringWithString:piece]];
    return pieces;
}

NSString* PLBandLyrics(NSArray* lines, double time)
{
    NSUInteger index = PLLyricLineAt(lines, time);
    if (index == NSNotFound)
        return nil;
    PLLyricLine* line = [lines objectAtIndex:index];
    if ([line.text length] == 0)
        return nil;
    double length = index + 1 < [lines count]
        ? [(PLLyricLine*)[lines objectAtIndex:index + 1] time] - line.time
        : LastLine;
    NSArray* pieces = Pieces(line.text);
    if ([pieces count] < 2 || length / [pieces count] < ShortestPiece)
        return line.text;
    NSUInteger piece = (NSUInteger)((time - line.time) / length * [pieces count]);
    return [pieces objectAtIndex:MIN(piece, [pieces count] - 1)];
}
