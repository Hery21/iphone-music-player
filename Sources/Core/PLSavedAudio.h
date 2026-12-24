#import <Foundation/Foundation.h>

/// Addresses (NSURL) of the pieces in an HLS media playlist. Nil, with an error, if it is not a whole song or is protected.
NSArray *PLPiecesOfPlaylist(NSString *playlist, NSURL *address, NSError **error);

/// Makes one plain .m4a file out of a song's HLS pieces. The sound stays as it is: nothing is encoded again.
@interface PLSavedAudio : NSObject {
  @private
    NSMutableData *_sound;
    NSMutableData *_sizes;
    NSUInteger _profile;
    NSUInteger _rateIndex;
    NSUInteger _channels;
}
/// Adds a piece: AAC in ADTS frames, perhaps behind an ID3 tag. Returns NO, with an error, if it is something else.
- (BOOL)addPiece:(NSData *)piece error:(NSError **)error;
- (double)duration;
/// The whole file. The texts and `cover`, a JPEG, may be nil. Nil if there is no sound.
- (NSData *)fileWithTitle:(NSString *)title artist:(NSString *)artist album:(NSString *)album cover:(NSData *)cover;
@end
