#import <Foundation/Foundation.h>

/// Sends a request. Calls `completion` once, on the main queue, with either data or an error.
void PLSend(NSURLRequest *request, void (^completion)(NSData *data, NSError *error));

/// Like PLSend, for YouTube's media servers.
void PLSendForStream(NSURL *url, void (^completion)(NSData *data, NSError *error));

/// Where the sound of a song on YouTube comes from. Its addresses are HLS playlists that work for some hours. They
/// contain the user's IP address: never log them.
@interface PLStream : NSObject
/// Only sound. May be nil.
@property (nonatomic, strong) NSURL *sound;
/// With the picture as well.
@property (nonatomic, strong) NSURL *master;
@property (nonatomic) double loudness;
/// Of `sound`. 0 if not known.
@property (nonatomic) double bitsPerSecond;
@end

/// The only code that asks YouTube for a song. It asks once: a refusal is an answer.
void PLLoadStream(NSString *videoID, void (^completion)(PLStream *stream, NSError *error));

/// Forgets a stream that no longer works, so that the next PLLoadStream asks for a new one.
void PLForgetStream(NSString *videoID);

/// Whether YouTube said a short while ago that this could be a robot. Until then PLLoadStream does not ask it again.
BOOL PLYouTubeIsRefusing(void);
