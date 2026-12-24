#import <Foundation/Foundation.h>

/// Requests to YouTube's private "InnerTube" API, signed out. From OldTube, reduced to music.
/// Players are asked for as the visionOS app, whose stream URLs need no signature or token.
/// Lists are asked for as YouTube Music's website.

extern NSString *const YTInnerTubeErrorDomain;

/// The user agent that YouTube expects with the player request and with its streams.
NSString *YTPlayerUserAgent(void);

/// Asks for an anonymous visitor ID, which the player request needs.
NSURLRequest *YTVisitorRequest(void);
NSString *YTVisitorDataFromReply(NSData *reply, NSError **error);

/// Asks how to play a song. YTPlayerInfoFromReply reads the reply.
NSURLRequest *YTPlayerRequest(NSString *videoID, NSString *visitorData);

/// Searches YouTube Music for songs. YTSongsFromReply reads the reply.
NSURLRequest *YTSongSearchRequest(NSString *query);
