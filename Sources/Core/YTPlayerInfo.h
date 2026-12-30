#import <Foundation/Foundation.h>

/// Where YouTube says a song can be played from.
@interface YTPlayerInfo : NSObject {
  @private
    NSURL *_playlistURL;
    NSString *_audioTrackID;
    double _loudness;
    double _bitsPerSecond;
}
/// The HLS master playlist. It contains the user's IP address: never log it.
@property (nonatomic, copy) NSURL *playlistURL;
/// The original sound of a video that has dubs. Otherwise nil.
@property (nonatomic, copy) NSString *audioTrackID;
/// How much louder than YouTube's usual level the song is, in decibels. Negative if it is quieter.
@property (nonatomic) double loudness;
/// Of the AAC sound. 0 if not known.
@property (nonatomic) double bitsPerSecond;
@end

/// The volume, from 0 to 1, that brings a song of this loudness to the usual level. Quiet songs stay as they are.
double YTVolumeForLoudness(double loudness);

/// If YouTube refuses the song, `error` holds its reason.
YTPlayerInfo *YTPlayerInfoFromReply(NSData *reply, NSError **error);

/// Whether YouTube took the app for a robot. It then refuses every song for a while, so asking for others is of no use.
BOOL YTIsBotCheck(NSError *error);

/// The address of the playlist with only sound (AAC), found in the HLS master playlist from `masterURL`.
/// Nil if there is none. `audioTrackID` is preferred if there are several languages.
NSURL *YTSoundPlaylistURL(NSString *master, NSURL *masterURL, NSString *audioTrackID);
