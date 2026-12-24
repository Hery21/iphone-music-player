#import "PLLyrics.h"

#import "YTJSON.h"

#include <math.h>

@implementation PLLyricLine
@synthesize text = _text;
@synthesize time = _time;
@end

static PLLyricLine *Line(NSString *text, double time) {
    PLLyricLine *line = [[PLLyricLine alloc] init];
    line.text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    line.time = time;
    return line;
}

/// The time in a tag such as "01:23.45". Negative for others, such as "ar:Name".
static double TimeInTag(NSString *tag) {
    NSArray *parts = [tag componentsSeparatedByString:@":"];
    if ([parts count] < 2) return -1;
    double time = 0;
    for (NSString *part in parts) {
        NSCharacterSet *others = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789."] invertedSet];
        if ([part length] == 0 || [part rangeOfCharacterFromSet:others].location != NSNotFound) return -1;
        time = time * 60 + [part doubleValue];
    }
    return time;
}

NSArray *PLLyricsFromText(NSString *text) {
    NSMutableArray *timed = [NSMutableArray array], *plain = [NSMutableArray array];
    double offset = 0;
    text = [text stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"];
    for (NSString *line in [text componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *rest = line;
        NSMutableArray *times = [NSMutableArray array];
        BOOL isInfo = NO;
        // A line that is sung more than once has several times.
        while ([rest hasPrefix:@"["]) {
            NSRange end = [rest rangeOfString:@"]"];
            if (end.location == NSNotFound) break;
            NSString *tag = [rest substringWithRange:NSMakeRange(1, end.location - 1)];
            double time = TimeInTag(tag);
            if (time >= 0) {
                [times addObject:[NSNumber numberWithDouble:time]];
            } else if ([tag rangeOfString:@":"].location != NSNotFound) {
                if ([tag hasPrefix:@"offset:"]) offset = [[tag substringFromIndex:7] doubleValue] / 1000;
                isInfo = YES;
            } else {
                break; // "[Chorus]" is text.
            }
            rest = [rest substringFromIndex:NSMaxRange(end)];
        }
        for (NSNumber *time in times) [timed addObject:Line(rest, [time doubleValue])];
        if ([times count] == 0 && !isInfo) [plain addObject:Line(rest, -1)];
    }
    if ([timed count]) {
        // A positive offset means earlier.
        for (PLLyricLine *line in timed) line.time = MAX(0, line.time - offset);
        NSSortDescriptor *byTime = [NSSortDescriptor sortDescriptorWithKey:@"time" ascending:YES];
        return [timed sortedArrayUsingDescriptors:@[ byTime ]];
    }
    while ([plain count] && [[[plain lastObject] text] length] == 0) [plain removeLastObject];
    while ([plain count] && [[[plain objectAtIndex:0] text] length] == 0) [plain removeObjectAtIndex:0];
    return plain;
}

NSUInteger PLLyricLineAt(NSArray *lines, double time) {
    NSUInteger found = NSNotFound;
    for (NSUInteger i = 0; i < [lines count]; i++) {
        double start = [(PLLyricLine *)[lines objectAtIndex:i] time];
        if (start < 0 || start > time) break;
        found = i;
    }
    return found;
}

static NSString *Escaped(NSString *value) {
    NSMutableCharacterSet *allowed = [NSMutableCharacterSet alphanumericCharacterSet];
    [allowed addCharactersInString:@"-._~"];
    return [value stringByAddingPercentEncodingWithAllowedCharacters:allowed];
}

/// Without additions such as "(feat. Ann)" or "[Remastered 2009]", which LRCLib may not have in its title.
static NSString *Plain(NSString *title) {
    NSRange addition = [title rangeOfString:@"\\s*[(\\[]" options:NSRegularExpressionSearch];
    NSString *plain = addition.location == NSNotFound ? title : [title substringToIndex:addition.location];
    return [plain length] ? plain : title;
}

/// The first of several artists.
static NSString *FirstArtist(NSString *artist) {
    return [[[[artist componentsSeparatedByString:@" & "] objectAtIndex:0] componentsSeparatedByString:@", "] objectAtIndex:0];
}

NSURLRequest *PLLyricsRequest(NSString *title, NSString *artist) {
    NSMutableString *url = [NSMutableString stringWithFormat:@"https://lrclib.net/api/search?track_name=%@", Escaped(Plain(title))];
    if ([artist length]) [url appendFormat:@"&artist_name=%@", Escaped(FirstArtist(artist))];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    [request setTimeoutInterval:20];
    return request;
}

NSString *PLLyricsTextFromReply(NSData *reply, double duration) {
    id results = [reply length] ? [NSJSONSerialization JSONObjectWithData:reply options:0 error:NULL] : nil;
    if (![results isKindOfClass:[NSArray class]]) return nil;
    for (NSString *key in @[ @"syncedLyrics", @"plainLyrics" ]) {
        NSString *best = nil;
        double bestDifference = 4; // More seconds than this are another version.
        for (id result in results) {
            NSString *text = YTValueAt(result, key, [NSString class]);
            NSNumber *length = YTValueAt(result, @"duration", [NSNumber class]);
            double difference = duration > 0 && length ? fabs([length doubleValue] - duration) : 0;
            if ([text length] == 0 || difference >= bestDifference) continue;
            best = text;
            bestDifference = difference;
        }
        if (best) return best;
    }
    return nil;
}
