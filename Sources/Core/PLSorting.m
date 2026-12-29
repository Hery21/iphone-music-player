#import "PLSorting.h"

#import "PLSong.h"

@implementation PLGroup
@synthesize name = _name;
@synthesize detail = _detail;
@synthesize songs = _songs;
@end

/// Lower case, without accents.
static NSString *Folded(NSString *text) {
    text = [(text ?: @"") lowercaseString];
    if ([text canBeConvertedToEncoding:NSASCIIStringEncoding]) return text;
    NSString *apart = [text decomposedStringWithCanonicalMapping];
    NSMutableString *folded = [NSMutableString string];
    for (NSUInteger i = 0; i < [apart length]; i++) {
        unichar character = [apart characterAtIndex:i];
        BOOL isAccent = character >= 0x300 && character < 0x370;
        if (!isAccent) [folded appendString:[apart substringWithRange:NSMakeRange(i, 1)]];
    }
    return folded;
}

static NSString *SortName(NSString *name) {
    NSString *folded = [Folded(name) stringByTrimmingCharactersInSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]];
    if ([folded hasPrefix:@"the "]) folded = [folded substringFromIndex:4];
    return folded;
}

NSString *PLSectionOfName(NSString *name) {
    NSString *sortName = SortName(name);
    unichar first = [sortName length] ? [sortName characterAtIndex:0] : '#';
    return first >= 'a' && first <= 'z' ? [NSString stringWithFormat:@"%c", (char)(first - 'a' + 'A')] : @"#";
}

/// Sorts by the texts in `names`, which are made only once: a library can have thousands of songs.
static NSArray *SortedByNames(NSArray *objects, NSArray *names) {
    NSMutableArray *pairs = [NSMutableArray array];
    for (NSUInteger i = 0; i < [objects count]; i++) {
        NSString *name = SortName([names objectAtIndex:i]);
        // Names that begin with a letter come first, others under "#" at the end.
        BOOL isOther = [PLSectionOfName([names objectAtIndex:i]) isEqualToString:@"#"];
        [pairs addObject:@{ @"key" : [(isOther ? @"1" : @"0") stringByAppendingString:name], @"object" : [objects objectAtIndex:i] }];
    }
    NSSortDescriptor *byKey = [NSSortDescriptor sortDescriptorWithKey:@"key" ascending:YES];
    return [[pairs sortedArrayUsingDescriptors:@[ byKey ]] valueForKey:@"object"];
}

NSArray *PLSongsByTitle(NSArray *songs) {
    return SortedByNames(songs, [songs valueForKey:@"title"]);
}

static NSArray *Groups(NSArray *songs, BOOL albums) {
    NSMutableDictionary *found = [NSMutableDictionary dictionary];
    NSMutableArray *groups = [NSMutableArray array];
    for (PLSong *song in songs) {
        NSString *name = albums ? song.album : song.artist;
        if ([name length] == 0) continue;
        NSString *key = Folded(name);
        PLGroup *group = [found objectForKey:key];
        if (!group) {
            group = [[PLGroup alloc] init];
            group.name = name;
            group.detail = albums ? song.artist : nil;
            group.songs = [NSArray array];
            [found setObject:group forKey:key];
            [groups addObject:group];
        }
        if (albums && ![Folded(group.detail) isEqualToString:Folded(song.artist)]) group.detail = @"Several artists";
        group.songs = [group.songs arrayByAddingObject:song];
    }
    return SortedByNames(groups, [groups valueForKey:@"name"]);
}

NSArray *PLAlbumsOfSongs(NSArray *songs) {
    return Groups(songs, YES);
}

NSArray *PLArtistsOfSongs(NSArray *songs) {
    return Groups(songs, NO);
}

NSArray *PLRandomSongs(NSArray *songs, PLSong *song, NSUInteger count) {
    NSMutableArray *rest = [NSMutableArray arrayWithArray:songs];
    if (song) [rest removeObject:song];
    // Only as many as are wanted are drawn: a library can have thousands.
    NSUInteger wanted = MIN(count, [rest count]);
    for (NSUInteger i = 0; i < wanted; i++) {
        [rest exchangeObjectAtIndex:i withObjectAtIndex:i + arc4random_uniform((uint32_t)([rest count] - i))];
    }
    return [rest subarrayWithRange:NSMakeRange(0, wanted)];
}

NSArray *PLSongsMatching(NSArray *songs, NSString *query) {
    NSMutableArray *words = [NSMutableArray array];
    for (NSString *word in [Folded(query) componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]) {
        if ([word length]) [words addObject:word];
    }
    if ([words count] == 0) return songs;
    NSMutableArray *matches = [NSMutableArray array];
    for (PLSong *song in songs) {
        NSString *text = Folded([NSString stringWithFormat:@"%@ %@ %@", song.title, song.artist ?: @"", song.album ?: @""]);
        BOOL matchesAll = YES;
        for (NSString *word in words) {
            if ([text rangeOfString:word].location == NSNotFound) matchesAll = NO;
        }
        if (matchesAll) [matches addObject:song];
    }
    return matches;
}
