#import <Foundation/Foundation.h>

@class PLSong;

/// Songs of one album or artist.
@interface PLGroup : NSObject {
  @private
    NSString *_name;
    NSString *_detail;
    NSArray *_songs;
}
@property (nonatomic, copy) NSString *name;
/// An album's artist. Nil for an artist.
@property (nonatomic, copy) NSString *detail;
@property (nonatomic, copy) NSArray *songs;
@end

/// By title, without regard to case, accents, or a leading "The".
NSArray *PLSongsByTitle(NSArray *songs);
/// PLGroup objects by name. Songs without an album or artist are left out. An album keeps the order of `songs`.
NSArray *PLAlbumsOfSongs(NSArray *songs);
NSArray *PLArtistsOfSongs(NSArray *songs);

/// The letter to list a name under: "A" to "Z", or "#".
NSString *PLSectionOfName(NSString *name);

/// Up to `count` songs in random order, without `song`.
NSArray *PLRandomSongs(NSArray *songs, PLSong *song, NSUInteger count);

/// Songs with every word of the query in the title, artist or album. All songs if it has no words.
NSArray *PLSongsMatching(NSArray *songs, NSString *query);
