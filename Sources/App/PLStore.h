#import <Foundation/Foundation.h>

@class MPMediaItem;
@class PLGroup;
@class PLLibrary;
@class PLSong;

/// Sent on the main queue when any songs, lists or downloads changed.
extern NSNotificationName const PLStoreDidChange;

/// All songs and where they are. Use it on the main queue.
@interface PLStore : NSObject

+ (PLStore *)shared;

/// The user's lists. After changing it, call `changed`.
@property (nonatomic, readonly) PLLibrary *library;
- (void)changed;

/// Every song on this phone, by title: from the Music app, given to this app, or saved from YouTube.
@property (nonatomic, readonly) NSArray<PLSong *> *phoneSongs;
/// The Music app's playlists.
@property (nonatomic, readonly) NSArray<PLGroup *> *phonePlaylists;
/// What came of reading the Music app, for the user.
@property (nonatomic, readonly) NSString *musicAppText;
@property (nonatomic, readonly) BOOL needsMusicAccess;
@property (nonatomic, readonly) BOOL isReading;

/// Asks for access to the Music app if needed, and reads all songs again.
- (void)read;
/// Copies a file into this app.
- (void)importFile:(NSURL *)url;

/// Where to play a song from without the internet. Nil if it is not on this phone.
- (NSURL *)localURLOfSong:(PLSong *)song;
- (BOOL)isOnPhone:(PLSong *)song;
/// The Music app's entry for a song. Nil for others.
- (MPMediaItem *)musicItemOfSong:(PLSong *)song;

/// Where saved songs, their covers, and lyrics are.
- (NSURL *)savedFileOfVideo:(NSString *)videoID extension:(NSString *)extension;
- (NSURL *)folderNamed:(NSString *)name;
- (unsigned long long)savedSize;
- (void)removeSavedSong:(PLSong *)song;
- (void)deleteImportedSong:(PLSong *)song;

#if PL_DEMO
- (void)useDemoSongs:(NSArray<PLSong *> *)songs;
#endif

@end
