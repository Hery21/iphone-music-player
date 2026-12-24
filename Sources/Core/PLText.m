#import "PLText.h"

NSString *PLTimeText(double seconds) {
    long total = seconds > 0 ? (long)seconds : 0;
    if (total < 3600) return [NSString stringWithFormat:@"%ld:%02ld", total / 60, total % 60];
    return [NSString stringWithFormat:@"%ld:%02ld:%02ld", total / 3600, total / 60 % 60, total % 60];
}

double PLSecondsFromText(NSString *text) {
    if ([text rangeOfString:@"^[0-9]+(:[0-5][0-9]){1,2}$" options:NSRegularExpressionSearch].location == NSNotFound || !text) return 0;
    double seconds = 0;
    for (NSString *part in [text componentsSeparatedByString:@":"]) seconds = seconds * 60 + [part doubleValue];
    return seconds;
}

NSString *PLCountText(NSUInteger count, NSString *noun) {
    return [NSString stringWithFormat:@"%lu %@%@", (unsigned long)count, noun, count == 1 ? @"" : @"s"];
}

NSUInteger PLNumberOfName(NSString *name) {
    uint32_t number = 0;
    for (NSUInteger i = 0; i < [name length]; i++) number = number * 31 + [name characterAtIndex:i];
    return number;
}

NSString *PLSizeText(unsigned long long bytes) {
    double megabytes = bytes / 1e6;
    if (megabytes >= 1000) return [NSString stringWithFormat:@"%.1f GB", megabytes / 1000];
    return [NSString stringWithFormat:@"%.0f MB", megabytes];
}
