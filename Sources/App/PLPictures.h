#import <UIKit/UIKit.h>

@class PLSong;

/// The cover of a song, square, `points` wide. Calls `completion` on the main queue: at once if the cover is known,
/// or later, with nil if there is none.
void PLLoadCover(PLSong *song, CGFloat points, void (^completion)(UIImage *image));
#if PL_DEMO
/// Stands for the cover of every song.
extern UIImage *PLDemoCover;
#endif
/// The same for a picture on the internet.
void PLLoadPicture(NSString *url, CGFloat points, void (^completion)(UIImage *image));
