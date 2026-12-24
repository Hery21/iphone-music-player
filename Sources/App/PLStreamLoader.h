#import <Foundation/Foundation.h>

/// Sends a request. Calls `completion` once, on the main queue, with either data or an error.
void PLSend(NSURLRequest *request, void (^completion)(NSData *data, NSError *error));

/// The only code that knows where a YouTube song's sound comes from. Both URLs are HLS playlists:
/// `sound` has only sound and may be nil, `master` has the picture as well.
void PLLoadStream(NSString *videoID, void (^completion)(NSURL *sound, NSURL *master, NSError *error));
