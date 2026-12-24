#import <Foundation/Foundation.h>

/// "3:45" or "1:02:03".
NSString *PLTimeText(double seconds);
/// Seconds in a text like those. 0 for any other text.
double PLSecondsFromText(NSString *text);
/// "1 song" or "24 songs".
NSString *PLCountText(NSUInteger count, NSString *noun);
/// "340 MB" or "1.2 GB".
NSString *PLSizeText(unsigned long long bytes);
