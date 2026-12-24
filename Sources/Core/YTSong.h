#import <Foundation/Foundation.h>

/// A song on YouTube Music.
@interface YTSong : NSObject {
  @private
    NSString *_videoID;
    NSString *_title;
    NSString *_artist;
}
@property (nonatomic, copy) NSString *videoID;
@property (nonatomic, copy) NSString *title;
/// May be nil.
@property (nonatomic, copy) NSString *artist;
@end

/// The songs anywhere in a reply from YouTube Music, in order, each once. Nil, with an error, if it is no reply.
NSArray *YTSongsFromReply(NSData *reply, NSError **error);
