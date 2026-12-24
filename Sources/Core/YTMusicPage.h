#import <Foundation/Foundation.h>

/// An album, artist or playlist on YouTube Music.
@interface YTCard : NSObject {
  @private
    NSString *_browseID;
    NSString *_title;
    NSString *_subtitle;
    NSString *_imageURL;
}
@property (nonatomic, copy) NSString *browseID;
@property (nonatomic, copy) NSString *title;
/// These may be nil.
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, copy) NSString *imageURL;

- (BOOL)isArtist;
- (NSDictionary *)dictionary;
/// Nil without ID or title.
+ (YTCard *)cardWithDictionary:(NSDictionary *)dictionary;
@end

/// Any page of YouTube Music: search results, an album, an artist, a playlist, the charts or a radio.
@interface YTMusicPage : NSObject {
  @private
    NSString *_title;
    NSString *_subtitle;
    NSString *_imageURL;
    NSArray *_songs;
    NSArray *_cards;
    NSString *_continuation;
}
/// Of albums, artists and playlists. Otherwise nil.
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, copy) NSString *imageURL;
/// PLSong objects, in order, each once.
@property (nonatomic, copy) NSArray *songs;
/// YTCard objects, in order, each once.
@property (nonatomic, copy) NSArray *cards;
/// For YTMoreRequest. Nil at the end of the list.
@property (nonatomic, copy) NSString *continuation;
@end

/// Nil, with an error, if it is no reply of YouTube's.
YTMusicPage *YTMusicPageFromReply(NSData *reply, NSError **error);

/// What a link to YouTube or YouTube Music leads to: {"videoID": …}, {"browseID": …}, or nil if it is none.
/// A link to a song within a playlist gives the song.
NSDictionary *YTTargetOfLink(NSString *link);
