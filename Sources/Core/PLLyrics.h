#import <Foundation/Foundation.h>

/// One line of a song's words.
@interface PLLyricLine : NSObject {
  @private
    NSString *_text;
    double _time;
}
/// Empty where only music plays.
@property (nonatomic, copy) NSString *text;
/// When it is sung, in seconds. Negative if not known.
@property (nonatomic) double time;
@end

/// Reads lyrics as LRC ("[01:23.45]words") or as plain text. Returns PLLyricLine objects, in order of time
/// if they have times. Empty if there are no words.
NSArray *PLLyricsFromText(NSString *text);

/// The place of the line that is sung at `time`. NSNotFound before the first one, or if the lines have no times.
NSUInteger PLLyricLineAt(NSArray *lines, double time);

/// Asks LRCLib, a free collection of lyrics, for a song. `album` may be nil, `duration` 0.
NSURLRequest *PLLyricsRequest(NSString *title, NSString *artist, NSString *album, double duration);
/// The text for PLLyricsFromText, with times if there are any. Nil if the reply has none.
NSString *PLLyricsTextFromReply(NSData *reply);
