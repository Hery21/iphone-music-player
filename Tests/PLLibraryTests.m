#import "PLLibrary.h"
#import "PLSong.h"
#import "YTMusicPage.h"
#import "YTTest.h"

static NSString *Path(void) {
    return [NSTemporaryDirectory() stringByAppendingPathComponent:@"pl-library-test.json"];
}

static PLSong *Song(NSString *name) {
    return PLSongMake(@"youtube", name, name, nil);
}

static NSString *Titles(NSArray *songs) {
    return [[songs valueForKey:@"title"] componentsJoinedByString:@""];
}

static PLLibrary *Library(void) {
    return [[PLLibrary alloc] initWithPath:Path()];
}

static void KeepsLists(void) {
    PLLibrary *library = Library();
    [library setSong:Song(@"a") inList:PLListRecent to:YES];
    [library setSong:Song(@"b") inList:PLListRecent to:YES];
    [library setSong:Song(@"a") inList:PLListRecent to:YES];
    [library setSong:Song(@"c") inList:PLListFavourites to:YES];
    [library setSong:Song(@"d") inList:PLListFavourites to:YES];
    [library setSong:Song(@"c") inList:PLListFavourites to:NO];
    [library setSong:nil inList:PLListFavourites to:YES];
    library = Library();
    YTAssertEqual(Titles([library songsInList:PLListRecent]), @"ab");
    YTAssertEqual(Titles([library songsInList:PLListFavourites]), @"d");
    YTAssert([library isSong:Song(@"d") inList:PLListFavourites]);
    YTAssert(![library isSong:Song(@"c") inList:PLListFavourites]);
    YTAssert(![library isSong:nil inList:PLListFavourites]);
}

static void ForgetsOldRecentSongs(void) {
    PLLibrary *library = Library();
    for (int i = 0; i < 205; i++) [library setSong:Song([NSString stringWithFormat:@"%d", i]) inList:PLListRecent to:YES];
    YTAssert([[library songsInList:PLListRecent] count] == 200);
    YTAssertEqual([[[library songsInList:PLListRecent] objectAtIndex:0] title], @"204");
}

static void KeepsPlaylists(void) {
    PLLibrary *library = Library();
    YTAssertEqual([library addPlaylistNamed:@"  " songs:nil], nil);
    PLPlaylist *gone = [library addPlaylistNamed:@"Gone" songs:nil];
    PLPlaylist *playlist = [library addPlaylistNamed:@" Rain " songs:@[ Song(@"a") ]];
    [library addSongs:@[ Song(@"b"), Song(@"a"), Song(@"c") ] toPlaylist:playlist];
    [library deletePlaylist:gone];
    [library renamePlaylist:playlist to:@""];
    YTAssertEqual(Titles([playlist songs]), @"abac");
    [library removeSongAt:0 fromPlaylist:playlist];
    [library removeSongAt:7 fromPlaylist:playlist];
    [library moveSongFrom:2 to:0 inPlaylist:playlist];
    [library moveSongFrom:2 to:3 inPlaylist:playlist];
    library = Library();
    YTAssert([[library playlists] count] == 1);
    YTAssertEqual([[[library playlists] objectAtIndex:0] name], @"Rain");
    YTAssertEqual(Titles([[[library playlists] objectAtIndex:0] songs]), @"cba");
}

static void KeepsCards(void) {
    YTCard *card = [YTCard cardWithDictionary:@{ @"browseID" : @"VL1", @"title" : @"One" }];
    PLLibrary *library = Library();
    [library setCard:card kept:YES];
    [library setCard:card kept:YES];
    library = Library();
    YTAssert([[library cards] count] == 1);
    YTAssert([library hasCard:@"VL1"]);
    [library setCard:card kept:NO];
    YTAssert(![library hasCard:@"VL1"]);
    YTAssert(![library hasCard:nil]);
}

static void SetsADamagedFileAside(void) {
    [@"{\"favourites\":[{" writeToFile:Path() atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    YTAssertEqual([Library() playlists], @[]);
    YTAssert([[NSFileManager defaultManager] fileExistsAtPath:[Path() stringByAppendingString:@".bad"]]);
    [@"{\"favourites\":[5,{}],\"playlists\":[{\"id\":\"1\"}],\"cards\":7}" writeToFile:Path() atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    YTAssertEqual([Library() songsInList:PLListFavourites], @[]);
}

void YTRunLibraryTests(void) {
    void (*tests[])(void) = { KeepsLists, ForgetsOldRecentSongs, KeepsPlaylists, KeepsCards, SetsADamagedFileAside };
    for (int i = 0; i < 5; i++) {
        [[NSFileManager defaultManager] removeItemAtPath:Path() error:NULL];
        tests[i]();
    }
}
