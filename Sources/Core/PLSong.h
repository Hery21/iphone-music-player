#import <Foundation/Foundation.h>

/// A song, wherever it is. Its ID says where:
/// "phone:123" is in the Music app, "file:Name.mp3" is a file given to this app, "youtube:abc" is on YouTube Music.
@interface PLSong : NSObject {
  @private
    NSString *_songID;
    NSString *_title;
    NSString *_artist;
    NSString *_album;
    double _duration;
    double _loudness;
    NSString *_imageURL;
    NSString *_artistID;
    NSString *_albumID;
}
@property (nonatomic, copy) NSString *songID;
@property (nonatomic, copy) NSString *title;
/// These may be nil.
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *album;
/// In seconds. 0 if not known.
@property (nonatomic) double duration;
/// See YTVolumeForLoudness. 0 if not known.
@property (nonatomic) double loudness;
/// A picture on the internet. Nil for songs on the phone.
@property (nonatomic, copy) NSString *imageURL;
/// The pages of its artist and album on YouTube Music.
@property (nonatomic, copy) NSString *artistID;
@property (nonatomic, copy) NSString *albumID;

/// Nil unless the song is on YouTube Music.
- (NSString *)videoID;
/// Nil unless the song is a file given to this app.
- (NSString *)fileName;

/// For the library's file. A dictionary without ID or title gives nil.
- (NSDictionary *)dictionary;
+ (PLSong *)songWithDictionary:(NSDictionary *)dictionary;

/// Songs are equal if their IDs are.
- (BOOL)isEqual:(id)other;
@end

PLSong *PLSongMake(NSString *kind, NSString *place, NSString *title, NSString *artist);
