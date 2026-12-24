#import <Foundation/Foundation.h>

/// Where YouTube says a song can be played from.
@interface YTPlayerInfo : NSObject {
  @private
    NSURL *_playlistURL;
    NSString *_audioTrackID;
}
/// The HLS master playlist. It contains the user's IP address: never log it.
@property (nonatomic, copy) NSURL *playlistURL;
/// The original sound of a video that has dubs. Otherwise nil.
@property (nonatomic, copy) NSString *audioTrackID;
@end

/// If YouTube refuses the song, `error` holds its reason.
YTPlayerInfo *YTPlayerInfoFromReply(NSData *reply, NSError **error);

/// The address of the playlist with only sound (AAC), found in the HLS master playlist from `masterURL`.
/// Nil if there is none. `audioTrackID` is preferred if there are several languages.
NSURL *YTSoundPlaylistURL(NSString *master, NSURL *masterURL, NSString *audioTrackID);
