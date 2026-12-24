#import <Foundation/Foundation.h>

@class PLSong;

/// Finds a song's lyrics: in the song itself, kept from an earlier time, or at LRCLib, and then keeps them.
/// Calls `completion` on the main queue with PLLyricLine objects, or with none and the reason.
void PLLoadLyrics(PLSong *song, void (^completion)(NSArray *lines, NSString *problem));
