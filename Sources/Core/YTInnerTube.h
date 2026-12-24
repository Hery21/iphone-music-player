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

typedef enum { YTFilterSongs, YTFilterAlbums, YTFilterArtists, YTFilterPlaylists } YTFilter;

// Pages of YouTube Music. YTMusicPageFromReply reads the replies.

NSURLRequest *YTSearchRequest(NSString *query, YTFilter filter);
/// An album, artist or playlist, or one of the pages below.
NSURLRequest *YTBrowseRequest(NSString *browseID);
extern NSString *const YTChartsPage;
extern NSString *const YTNewAlbumsPage;
/// Songs that go with this one.
NSURLRequest *YTRadioRequest(NSString *videoID);
/// What comes after a page that `request` brought.
NSURLRequest *YTMoreRequest(NSURLRequest *request, NSString *continuation);
