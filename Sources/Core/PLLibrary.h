#import <Foundation/Foundation.h>

@class PLSong;
@class YTCard;

/// A playlist made in this app.
@interface PLPlaylist : NSObject {
  @private
    NSString *_playlistID;
    NSString *_name;
    NSArray *_songs;
}
@property (nonatomic, copy) NSString *playlistID;
@property (nonatomic, copy) NSString *name;
/// PLSong objects.
@property (nonatomic, copy) NSArray *songs;
@end

extern NSString *const PLListFavourites;
/// Last played first, at most 200.
extern NSString *const PLListRecent;
/// Songs from YouTube Music whose file is on the phone.
extern NSString *const PLListSaved;
/// Files given to this app.
extern NSString *const PLListImported;

/// What the user keeps, in one JSON file that every change saves. The songs in the Music app are not in it.
/// Use it on one thread only.
@interface PLLibrary : NSObject {
  @private
    NSString *_path;
    NSMutableDictionary *_lists;
    NSMutableArray *_playlists;
    NSMutableArray *_cards;
}

/// Reads the file, if there is one. A damaged file is kept beside it as "<name>.bad".
- (instancetype)initWithPath:(NSString *)path;

- (NSArray *)songsInList:(NSString *)list;
- (BOOL)isSong:(PLSong *)song inList:(NSString *)list;
/// Puts the song first in the list, or takes it out.
- (void)setSong:(PLSong *)song inList:(NSString *)list to:(BOOL)isIn;

/// PLPlaylist objects, in the order they were made. Change one only through the methods below.
- (NSArray *)playlists;
/// Nil if the name is empty.
- (PLPlaylist *)addPlaylistNamed:(NSString *)name songs:(NSArray *)songs;
- (void)renamePlaylist:(PLPlaylist *)playlist to:(NSString *)name;
- (void)deletePlaylist:(PLPlaylist *)playlist;
- (void)addSongs:(NSArray *)songs toPlaylist:(PLPlaylist *)playlist;
- (void)removeSongAt:(NSUInteger)index fromPlaylist:(PLPlaylist *)playlist;
- (void)moveSongFrom:(NSUInteger)from to:(NSUInteger)to inPlaylist:(PLPlaylist *)playlist;

/// Albums and playlists on YouTube Music that the user keeps: YTCard objects, last added first.
- (NSArray *)cards;
- (BOOL)hasCard:(NSString *)browseID;
- (void)setCard:(YTCard *)card kept:(BOOL)kept;

@end
