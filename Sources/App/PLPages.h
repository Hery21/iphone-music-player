#import "PLPage.h"

@class PLSong;

/// What pages can ask for beyond their own rows. The root view controller does it.
@protocol PLNavigator <NSObject>
- (void)push:(PLPage *)page;
- (void)pop;
/// A short message that goes away by itself.
- (void)say:(NSString *)text;
- (void)askForText:(NSString *)title text:(NSString *)text placeholder:(NSString *)placeholder done:(void (^)(NSString *text))done;
- (void)confirm:(NSString *)title button:(NSString *)button done:(void (^)(void))done;
- (void)shareFile:(NSURL *)file;
@end

/// Makes all pages of the app. No page knows which look shows it.
@interface PLPages : NSObject

- (instancetype)initWithNavigator:(id<PLNavigator>)navigator;

- (PLPage *)songsPage;
- (PLPage *)playlistsPage;
- (PLPage *)searchPage;
- (PLPage *)settingsPage;
/// What plays next.
- (PLPage *)queuePage;
/// What can be done with a song.
- (PLPage *)optionsPageForSong:(PLSong *)song;

@end
