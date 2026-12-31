#import "PLPages.h"

#import "PLEqualizer.h"
#import "PLExpiry.h"
#import "PLLibrary.h"
#import "PLPlayer.h"
#import "PLReport.h"
#import "PLSaver.h"
#import "PLSettings.h"
#import "PLSong.h"
#import "PLSorting.h"
#import "PLStore.h"
#import "PLStreamLoader.h"
#import "PLText.h"
#import "YTInnerTube.h"
#import "YTMusicPage.h"

/// From this many rows on, a list has letters to jump to.
static const NSUInteger LongList = 40;

static PLStore *Store(void) {
    return [PLStore shared];
}

static PLLibrary *Library(void) {
    return [PLStore shared].library;
}

static PLPlayer *Player(void) {
    return [PLPlayer shared];
}

static void SetLetters(PLPage *page, NSArray<NSString *> *names, NSUInteger firstRow) {
    page.letters = nil;
    if (names.count < LongList) return;
    NSMutableArray *letters = [NSMutableArray array], *rows = [NSMutableArray array];
    [names enumerateObjectsUsingBlock:^(NSString *name, NSUInteger i, BOOL *stop) {
        NSString *letter = PLSectionOfName(name);
        if ([letter isEqualToString:letters.lastObject]) return;
        [letters addObject:letter];
        [rows addObject:@(firstRow + i)];
    }];
    page.letterRows = rows;
    page.letters = letters;
}

/// Fetches a page of YouTube Music part by part. The page holds it, and it does not hold the page.
@interface PLPageLoader : NSObject
@property (nonatomic, weak) PLPage *page;
@property (nonatomic, strong) NSURLRequest *request;
/// May add songs from this phone, so it is asked even if YouTube found nothing.
@property (nonatomic, copy) NSArray<PLRow *> * (^makeRows)(NSArray *songs, NSArray *cards);
/// Called with the first part.
@property (nonatomic, copy) void (^first)(YTMusicPage *part);
- (void)load:(NSURLRequest *)request;
- (void)showIfAny;
@end

@implementation PLPageLoader {
    NSMutableArray *_songs, *_cards;
}

- (instancetype)init {
    self = [super init];
    _songs = [NSMutableArray array];
    _cards = [NSMutableArray array];
    return self;
}

- (void)load:(NSURLRequest *)request {
    PLSend(request, ^(NSData *data, NSError *error) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSError *readError = error;
            YTMusicPage *part = data ? YTMusicPageFromReply(data, &readError) : nil;
            dispatch_async(dispatch_get_main_queue(), ^{ [self take:part error:readError]; });
        });
    });
}

- (void)take:(YTMusicPage *)part error:(NSError *)error {
    PLPage *page = self.page;
    if (!page || page.token != self) return;
    if (!part) {
        PLLog(@"YouTube Music: %@", PLDescribe(error));
        // What is there stays, without a note such as "Loading…".
        NSMutableArray *before = [page.rows mutableCopy];
        while (before.count && [(PLRow *)before.lastObject kind] == PLRowNote) [before removeLastObject];
        page.rows = [before arrayByAddingObject:[PLRow noteWithText:error.localizedDescription ?: @"It did not work."]];
        return [page changed];
    }
    BOOL isFirst = _songs.count + _cards.count == 0;
    for (PLSong *song in part.songs) {
        if (![_songs containsObject:song]) [_songs addObject:song];
    }
    [_cards addObjectsFromArray:part.cards];
    if (isFirst && self.first) self.first(part);
    [self show];
    page.loadMore = nil;
    if (part.continuation && part.songs.count + part.cards.count > 0) {
        NSURLRequest *more = YTMoreRequest(self.request, part.continuation);
        page.loadMore = ^(PLPage *page) {
            // Taking the block out of the page frees it, and what it holds, while it still runs. So these come first.
            PLPageLoader *loader = self;
            NSURLRequest *next = more;
            page.loadMore = nil;
            [loader load:next];
        };
    }
    [page changed];
}

- (void)show {
    NSArray *rows = self.makeRows(_songs, _cards);
    self.page.rows = rows.count ? rows : @[ [PLRow noteWithText:@"Nothing found."] ];
}

- (void)showIfAny {
    if (_songs.count + _cards.count) [self show];
}

@end

@interface PLPages ()
@property (nonatomic, weak) id<PLNavigator> navigator;
@end

@implementation PLPages

- (instancetype)initWithNavigator:(id<PLNavigator>)navigator {
    self = [super init];
    _navigator = navigator;
    return self;
}

#pragma mark - Rows

/// A song that plays together with the others around it.
- (PLRow *)rowForSong:(PLSong *)song at:(NSUInteger)index in:(NSArray<PLSong *> *)songs {
    PLRow *row = [PLRow rowOfKind:PLRowSong title:song.title];
    row.song = song;
    row.detail = song.artist;
    row.value = song.duration > 0 ? PLTimeText(song.duration) : nil;
    row.colors = PLNumberOfName(song.album ?: song.title);
    __weak typeof(self) weakSelf = self;
    row.action = ^{ [Player() playSongs:songs startingAt:index shuffled:Player().queue.shuffled]; };
    row.holdAction = ^{ [weakSelf.navigator push:[weakSelf optionsPageForSong:song]]; };
    return row;
}

- (NSArray<PLRow *> *)rowsForSongs:(NSArray<PLSong *> *)songs {
    NSMutableArray *rows = [NSMutableArray array];
    [songs enumerateObjectsUsingBlock:^(PLSong *song, NSUInteger i, BOOL *stop) { [rows addObject:[self rowForSong:song at:i in:songs]]; }];
    return rows;
}

/// Songs from YouTube Music say whether they are on the phone, or have a button to save them.
- (void)addSaveButtonTo:(PLRow *)row {
    PLSong *song = row.song;
    if (!song.videoID) return;
    if ([Store() isOnPhone:song]) {
        row.buttonIcon = @"check";
        row.buttonLabel = @"On this phone";
    } else if ([[PLSaver shared] isWaiting:song]) {
        row.buttonIcon = @"clock";
        row.buttonLabel = @"Being saved";
    } else {
        row.buttonIcon = @"save";
        row.buttonLabel = @"Save to this phone";
        row.buttonAction = ^{ [[PLSaver shared] saveSongs:@[ song ]]; };
    }
}

- (NSArray<PLRow *> *)onlineRowsForSongs:(NSArray<PLSong *> *)songs {
    NSArray<PLRow *> *rows = [self rowsForSongs:songs];
    for (PLRow *row in rows) [self addSaveButtonTo:row];
    return rows;
}

- (PLRow *)listRowWithTitle:(NSString *)title songs:(NSArray<PLSong *> *)songs open:(PLPage * (^)(void))page {
    PLRow *row = [PLRow rowOfKind:PLRowList title:title];
    row.value = [NSString stringWithFormat:@"%lu", (unsigned long)songs.count];
    row.detail = PLCountText(songs.count, @"song");
    row.song = songs.firstObject;
    row.colors = PLNumberOfName(title);
    __weak typeof(self) weakSelf = self;
    row.opens = YES;
    row.action = ^{ [weakSelf.navigator push:page()]; };
    return row;
}

- (PLRow *)rowForCard:(YTCard *)card {
    PLRow *row = [PLRow rowOfKind:PLRowList title:card.title];
    row.detail = card.subtitle;
    row.imageURL = card.imageURL;
    row.colors = PLNumberOfName(card.title);
    __weak typeof(self) weakSelf = self;
    row.opens = YES;
    row.action = ^{ [weakSelf.navigator push:[weakSelf pageForCard:card]]; };
    return row;
}

#pragma mark - Menu

- (PLPage *)menuPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"Deck";
    page.followsPlayer = YES;
    __weak typeof(self) weakSelf = self;
    page.reload = ^(PLPage *page) { page.rows = [weakSelf menuRows]; };
    page.reload(page);
    return page;
}

- (NSArray<PLRow *> *)menuRows {
    NSMutableArray *rows = [NSMutableArray array];
    __weak typeof(self) weakSelf = self;
    void (^add)(NSString *, NSString *, NSInteger, NSInteger) = ^(NSString *title, NSString *icon, NSInteger tab, NSInteger filter) {
        PLRow *row = [PLRow actionWithTitle:title icon:icon action:^{ [weakSelf.navigator openTab:tab filter:filter]; }];
        row.opens = YES;
        [rows addObject:row];
    };
    add(@"Playlists", @"lists", 1, -1);
    add(@"Cover Flow", @"songs", 0, 3);
    add(@"Songs", @"songs", 0, 0);
    add(@"Albums", @"songs", 0, 1);
    add(@"Artists", @"person", 0, 2);
    add(@"Search", @"search", 2, -1);
    add(@"Settings", @"gear", 3, -1);
    NSArray<PLSong *> *songs = Store().phoneSongs;
    if (songs.count) {
        [rows addObject:[PLRow actionWithTitle:@"Shuffle Songs" icon:@"shuffle" action:^{
            [Player() playSongs:songs startingAt:arc4random_uniform((uint32_t)songs.count) shuffled:YES];
            [weakSelf.navigator openPlayer];
        }]];
    }
    if (Player().song) {
        PLRow *row = [PLRow actionWithTitle:@"Now Playing" icon:@"play" action:^{ [weakSelf.navigator openPlayer]; }];
        row.opens = YES;
        [rows addObject:row];
    }
    return rows;
}

#pragma mark - Songs

- (PLPage *)songsPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"Songs";
    page.filters = @[ @"Songs", @"Albums", @"Artists", @"Cover Flow" ];
    __weak typeof(self) weakSelf = self;
    __weak PLPage *weakPage = page;
    page.changeFilter = ^(NSInteger filter) {
        weakPage.filter = filter;
        weakPage.scrollFraction = 0;
        weakPage.selectedRow = 0;
        weakPage.reload(weakPage);
        [weakPage changed];
    };
    page.reload = ^(PLPage *page) { [weakSelf fillSongsPage:page]; };
    page.reload(page);
    return page;
}

- (void)fillSongsPage:(PLPage *)page {
    NSArray<PLSong *> *songs = Store().phoneSongs;
    page.shuffle = songs.count ? ^{ [Player() playSongs:songs startingAt:arc4random_uniform((uint32_t)songs.count) shuffled:YES]; } : nil;
    page.kind = PLPagePlain;
    if (!songs.count) {
        page.letters = nil;
        page.rows = [self rowsWithoutSongs];
        return;
    }
    if (page.filter == 0) {
        page.rows = [self rowsForSongs:songs];
        return SetLetters(page, [songs valueForKey:@"title"], 0);
    }
    BOOL covers = page.filter == 3, albums = page.filter == 1 || covers;
    NSArray<PLGroup *> *groups = albums ? PLAlbumsOfSongs(songs) : PLArtistsOfSongs(songs);
    NSMutableArray *rows = [NSMutableArray array];
    for (PLGroup *group in groups) {
        PLRow *row = [self listRowWithTitle:group.name songs:group.songs open:^PLPage * { return [self pageForGroup:group]; }];
        if (albums) row.detail = group.detail;
        [rows addObject:row];
    }
    if (covers) {
        page.letters = nil;
        page.kind = rows.count ? PLPageCovers : PLPagePlain;
        page.rows = rows.count ? rows : @[ [PLRow noteWithText:@"None of your songs belongs to an album."] ];
        return;
    }
    page.rows = rows;
    SetLetters(page, [groups valueForKey:@"name"], 0);
}

- (NSArray<PLRow *> *)rowsWithoutSongs {
    if (Store().isReading) return @[ [PLRow noteWithText:@"Reading your songs…"] ];
    if (Store().needsMusicAccess) {
        return @[ [PLRow noteWithText:@"This app may not see your Music app yet. Turn on Media & Apple Music for it in the phone's Settings."],
                  [PLRow actionWithTitle:@"Open Settings" icon:@"gear" action:^{ [self openPhoneSettings]; }] ];
    }
    return @[ [PLRow noteWithText:@"No songs yet. Put some into the Music app, open sound files with this app, or save songs from Search."] ];
}

- (void)openPhoneSettings {
    // The string of UIApplicationOpenSettingsURLString, which would need UIKit here.
    [[NSNotificationCenter defaultCenter] postNotificationName:@"PLOpenPhoneSettings" object:nil];
}

/// An album, artist or playlist of songs that are at hand.
- (PLPage *)openPageWithTitle:(NSString *)title detail:(NSString *)detail songs:(NSArray<PLSong *> *)songs {
    PLPage *page = [[PLPage alloc] init];
    page.kind = PLPageOpen;
    page.title = title;
    page.colors = PLNumberOfName(title);
    [self fillOpenPage:page detail:detail songs:songs];
    return page;
}

- (void)fillOpenPage:(PLPage *)page detail:(NSString *)detail songs:(NSArray<PLSong *> *)songs {
    page.detail = detail ? [NSString stringWithFormat:@"%@, %@", detail, PLCountText(songs.count, @"song")] : PLCountText(songs.count, @"song");
    page.coverSong = songs.firstObject;
    page.rows = songs.count ? [self onlineRowsForSongs:songs] : @[ [PLRow noteWithText:@"Nothing here yet."] ];
    page.play = songs.count ? ^{ [Player() playSongs:songs startingAt:0 shuffled:NO]; } : nil;
    page.shuffle = songs.count ? ^{ [Player() playSongs:songs startingAt:arc4random_uniform((uint32_t)songs.count) shuffled:YES]; } : nil;
}

- (PLPage *)pageForGroup:(PLGroup *)group {
    return [self openPageWithTitle:group.name detail:group.detail songs:group.songs];
}

#pragma mark - Playlists

- (PLPage *)playlistsPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"Playlists";
    __weak typeof(self) weakSelf = self;
    page.reload = ^(PLPage *page) { page.rows = [weakSelf playlistRows]; };
    page.reload(page);
    return page;
}

- (NSArray<PLRow *> *)playlistRows {
    NSMutableArray *rows = [NSMutableArray array];
    for (PLPlaylist *playlist in Library().playlists) {
        PLRow *row = [self listRowWithTitle:playlist.name songs:playlist.songs open:^PLPage * { return [self pageForPlaylist:playlist]; }];
        row.holdAction = ^{ [self.navigator push:[self optionsPageForPlaylist:playlist]]; };
        [rows addObject:row];
    }
    for (PLGroup *playlist in Store().phonePlaylists) {
        [rows addObject:[self listRowWithTitle:playlist.name songs:playlist.songs open:^PLPage * { return [self pageForGroup:playlist]; }]];
    }
    for (YTCard *card in Library().cards) {
        PLRow *row = [self rowForCard:card];
        row.holdAction = ^{ [self.navigator push:[self optionsPageForCard:card]]; };
        [rows addObject:row];
    }
    NSArray *lists = @[ @[ @"Favourites", PLListFavourites ], @[ @"Recently played", PLListRecent ], @[ @"Saved from YouTube", PLListSaved ] ];
    for (NSArray *list in lists) {
        if ([Library() songsInList:list[1]].count) [rows addObject:[self rowForList:list[1] title:list[0]]];
    }
    [rows addObject:[PLRow actionWithTitle:@"New playlist" icon:@"plus" action:^{ [self makePlaylistWithSongs:@[] done:nil]; }]];
    [rows addObject:[PLRow actionWithTitle:@"Open a YouTube link" icon:@"link" action:^{ [self askForLink]; }]];
    return rows;
}

- (PLRow *)rowForList:(NSString *)list title:(NSString *)title {
    return [self listRowWithTitle:title
                            songs:[Library() songsInList:list]
                             open:^PLPage * {
                                 PLPage *page = [self openPageWithTitle:title detail:nil songs:@[]];
                                 page.reload = ^(PLPage *page) { [self fillOpenPage:page detail:nil songs:[Library() songsInList:list]]; };
                                 page.reload(page);
                                 return page;
                             }];
}

- (PLPage *)pageForPlaylist:(PLPlaylist *)playlist {
    PLPage *page = [self openPageWithTitle:playlist.name detail:nil songs:@[]];
    __weak typeof(self) weakSelf = self;
    page.reload = ^(PLPage *page) {
        page.title = playlist.name;
        [weakSelf fillOpenPage:page detail:nil songs:playlist.songs];
        if (!playlist.songs.count) page.rows = @[ [PLRow noteWithText:@"Hold a song anywhere to add it to this playlist."] ];
        [page.rows enumerateObjectsUsingBlock:^(PLRow *row, NSUInteger i, BOOL *stop) {
            if (row.song) row.holdAction = ^{ [weakSelf.navigator push:[weakSelf optionsPageForSongAt:i inPlaylist:playlist]]; };
        }];
    };
    page.reload(page);
    return page;
}

- (void)makePlaylistWithSongs:(NSArray<PLSong *> *)songs done:(void (^)(void))done {
    [self.navigator askForText:@"New playlist" text:nil placeholder:@"Name" done:^(NSString *name) {
        if (![Library() addPlaylistNamed:name songs:songs]) return;
        [Store() changed];
        if (done) done();
    }];
}

- (void)askForLink {
    [self.navigator askForText:@"Open a YouTube link" text:nil placeholder:@"https://music.youtube.com/…" done:^(NSString *link) {
        if (![self openLink:link]) [self.navigator say:@"That is no link to YouTube."];
    }];
}

- (BOOL)openLink:(NSString *)link {
    NSDictionary *target = YTTargetOfLink(link);
    if (target[@"videoID"]) {
        [self openVideo:target[@"videoID"]];
    } else if (target) {
        YTCard *card = [YTCard cardWithDictionary:@{ @"browseID" : target[@"browseID"], @"title" : @"YouTube Music" }];
        [self.navigator push:[self pageForCard:card]];
    }
    return target != nil;
}

/// The radio of a song begins with the song itself, with its name.
- (void)openVideo:(NSString *)videoID {
    PLSend(YTRadioRequest(videoID), ^(NSData *data, NSError *error) {
        YTMusicPage *found = data ? YTMusicPageFromReply(data, &error) : nil;
        PLSong *song = found.songs.firstObject;
        if (![song.videoID isEqualToString:videoID]) song = PLSongMake(@"youtube", videoID, @"YouTube song", nil);
        if (error) return [self.navigator say:error.localizedDescription];
        [Player() playSongs:@[ song ] startingAt:0 shuffled:NO];
    });
}

#pragma mark - YouTube Music

/// Shows a page of YouTube Music, and more of it when the user gets to its end. `rows` makes rows of each part.
- (void)loadRequest:(NSURLRequest *)request into:(PLPage *)page rows:(NSArray<PLRow *> * (^)(NSArray *songs, NSArray *cards))makeRows first:(void (^)(YTMusicPage *))first {
    page.rows = @[ [PLRow noteWithText:@"Loading…"] ];
    page.loadMore = nil;
    PLPageLoader *loader = [[PLPageLoader alloc] init];
    loader.page = page;
    loader.request = request;
    loader.makeRows = makeRows;
    loader.first = first;
    // A later request for the same page replaces this one.
    page.token = loader;
    page.reload = ^(PLPage *page) { [loader showIfAny]; };
    [loader load:request];
}

- (PLPage *)pageForCard:(YTCard *)card {
    PLPage *page = [[PLPage alloc] init];
    page.kind = PLPageOpen;
    page.title = card.title;
    page.detail = card.subtitle;
    page.imageURL = card.imageURL;
    page.colors = PLNumberOfName(card.title);
    __weak typeof(self) weakSelf = self;
    __weak PLPage *weakPage = page;
    BOOL isArtist = card.isArtist;
    [self loadRequest:YTBrowseRequest(card.browseID) into:page rows:^NSArray<PLRow *> *(NSArray *songs, NSArray *cards) {
        PLPage *page = weakPage;
        [weakSelf fillOpenPage:page detail:isArtist ? nil : card.subtitle songs:songs];
        page.coverSong = page.imageURL ? nil : songs.firstObject;
        NSMutableArray *rows = [NSMutableArray array];
        if (songs.count && !isArtist) [rows addObjectsFromArray:[weakSelf rowsToKeepCard:card songs:songs]];
        if (songs.count) [rows addObjectsFromArray:page.rows];
        // Below an album or playlist there are others like it, which are of no use here.
        if (isArtist || !songs.count) {
            for (YTCard *other in cards) [rows addObject:[weakSelf rowForCard:other]];
        }
        return rows;
    } first:^(YTMusicPage *part) {
        if (part.title) card.title = weakPage.title = part.title;
        if (part.subtitle) card.subtitle = part.subtitle;
        if (part.imageURL) card.imageURL = weakPage.imageURL = part.imageURL;
        weakPage.colors = PLNumberOfName(card.title);
    }];
    return page;
}

- (NSArray<PLRow *> *)rowsToKeepCard:(YTCard *)card songs:(NSArray<PLSong *> *)songs {
    BOOL isKept = [Library() hasCard:card.browseID];
    PLRow *keep = [PLRow actionWithTitle:isKept ? @"In your playlists" : @"Add to your playlists" icon:isKept ? @"check" : @"plus" action:^{
        [Library() setCard:card kept:!isKept];
        [Store() changed];
    }];
    NSMutableArray *missing = [NSMutableArray array];
    for (PLSong *song in songs) {
        if (![Store() isOnPhone:song] && ![[PLSaver shared] isWaiting:song]) [missing addObject:song];
    }
    if (!missing.count) return @[ keep ];
    NSArray *wanted = [missing copy];
    PLRow *save = [PLRow actionWithTitle:[NSString stringWithFormat:@"Save %@", PLCountText(wanted.count, @"song")] icon:@"save" action:^{
        [[PLSaver shared] saveSongs:wanted];
        [self.navigator say:@"Saving. See Settings for how far it is."];
    }];
    return @[ keep, save ];
}

#pragma mark - Search

- (PLPage *)searchPage {
    PLPage *page = [[PLPage alloc] init];
    page.kind = PLPageSearch;
    page.title = @"Search";
    page.query = @"";
    page.filters = @[ @"Songs", @"Albums", @"Artists", @"Playlists" ];
    __weak typeof(self) weakSelf = self;
    __weak PLPage *weakPage = page;
    page.changeQuery = ^(NSString *query, BOOL done) { [weakSelf search:query on:weakPage done:done]; };
    page.changeFilter = ^(NSInteger filter) {
        weakPage.filter = filter;
        [weakSelf search:weakPage.query on:weakPage done:YES];
    };
    [self showSearchStartOn:page];
    return page;
}

- (void)showSearchStartOn:(PLPage *)page {
    page.token = nil;
    page.loadMore = nil;
    page.reload = nil;
    NSMutableArray *rows = [NSMutableArray array];
    for (NSString *search in PLSettings.searches) {
        [rows addObject:[PLRow actionWithTitle:search icon:@"clock" action:^{ [self search:search on:page done:YES]; }]];
    }
    [rows addObject:[PLRow actionWithTitle:@"Charts" icon:@"heart" action:^{ [self pushPage:YTChartsPage title:@"Charts"]; }]];
    [rows addObject:[PLRow actionWithTitle:@"New albums" icon:@"songs" action:^{ [self pushPage:YTNewAlbumsPage title:@"New albums"]; }]];
    if (PLSettings.searches.count) {
        [rows addObject:[PLRow actionWithTitle:@"Forget these searches" icon:@"trash" action:^{
            [PLSettings clearSearches];
            [self showSearchStartOn:page];
        }]];
    }
    page.rows = rows;
    [page changed];
}

- (void)pushPage:(NSString *)browseID title:(NSString *)title {
    PLPage *page = [[PLPage alloc] init];
    page.title = title;
    [self loadRequest:YTBrowseRequest(browseID) into:page rows:^NSArray<PLRow *> *(NSArray *songs, NSArray *cards) {
        NSMutableArray *rows = [NSMutableArray array];
        for (YTCard *card in cards) [rows addObject:[self rowForCard:card]];
        return rows;
    } first:nil];
    [self.navigator push:page];
}

- (void)search:(NSString *)query on:(PLPage *)page done:(BOOL)done {
    query = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    page.query = query;
    page.scrollFraction = 0;
    page.selectedRow = 0;
    if (!query.length) return [self showSearchStartOn:page];
    if (done && [self openLink:query]) return;

    // Songs on the phone show while typing. YouTube is asked when the user is done.
    NSArray<PLSong *> *own = page.filter == YTFilterSongs ? PLSongsMatching(Store().phoneSongs, query) : @[];
    if (own.count > 20) own = [own subarrayWithRange:NSMakeRange(0, 20)];
    NSArray<PLRow * > * (^ownRows)(void) = ^NSArray<PLRow *> * {
        NSArray<PLRow *> *rows = [self rowsForSongs:own];
        for (PLRow *row in rows) row.detail = row.detail ? [row.detail stringByAppendingString:@", on this phone"] : @"On this phone";
        return rows;
    };
    if (!done) {
        page.token = nil;
        page.loadMore = nil;
        page.reload = nil;
        page.rows = ownRows();
        return [page changed];
    }
    [PLSettings addSearch:query];
    [self loadRequest:YTSearchRequest(query, (YTFilter)page.filter) into:page rows:^NSArray<PLRow *> *(NSArray *songs, NSArray *cards) {
        NSMutableArray *others = [NSMutableArray array], *rows = [NSMutableArray array];
        for (PLSong *song in songs) {
            if (![own containsObject:song]) [others addObject:song];
        }
        [rows addObjectsFromArray:ownRows()];
        [rows addObjectsFromArray:[self onlineRowsForSongs:others]];
        for (YTCard *card in cards) [rows addObject:[self rowForCard:card]];
        return rows;
    } first:nil];
    page.rows = [ownRows() arrayByAddingObject:[PLRow noteWithText:@"Asking YouTube Music…"]];
    [page changed];
}

#pragma mark - The queue

- (PLPage *)queuePage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"Up next";
    page.followsPlayer = YES;
    __weak typeof(self) weakSelf = self;
    page.reload = ^(PLPage *page) {
        NSMutableArray *rows = [NSMutableArray array];
        NSArray<PLSong *> *songs = Player().queue.upcomingItems;
        [songs enumerateObjectsUsingBlock:^(PLSong *song, NSUInteger i, BOOL *stop) {
            if (i >= 200) *stop = YES;
            PLRow *row = [weakSelf rowForSong:song at:i in:songs];
            row.action = ^{ [Player() skipToUpcomingAt:i]; };
            row.holdAction = ^{ [weakSelf.navigator push:[weakSelf optionsPageForUpcoming:song at:i]]; };
            [rows addObject:row];
        }];
        page.rows = rows.count ? rows : @[ [PLRow noteWithText:@"Nothing comes after this song."] ];
    };
    page.reload(page);
    return page;
}

- (PLPage *)optionsPageForUpcoming:(PLSong *)song at:(NSUInteger)index {
    NSMutableArray *rows = [NSMutableArray array];
    void (^add)(NSString *, NSString *, void (^)(void)) = ^(NSString *title, NSString *icon, void (^action)(void)) {
        [rows addObject:[PLRow actionWithTitle:title icon:icon action:^{
            // The queue may have moved on meanwhile.
            NSArray *upcoming = Player().queue.upcomingItems;
            if (index < upcoming.count && [upcoming[index] isEqual:song]) action();
            [self.navigator pop];
        }]];
    };
    if (index > 0) {
        add(@"Play it next", @"up", ^{ [Player() moveUpcomingFrom:index to:0]; });
        add(@"Move up", @"up", ^{ [Player() moveUpcomingFrom:index to:index - 1]; });
    }
    if (index + 1 < Player().queue.upcomingItems.count) add(@"Move down", @"down", ^{ [Player() moveUpcomingFrom:index to:index + 1]; });
    add(@"Take it out", @"trash", ^{ [Player() removeUpcomingAt:index]; });
    PLPage *page = [[PLPage alloc] init];
    page.isOptions = YES;
    page.title = song.title;
    page.rows = [[self optionRowsForSong:song] arrayByAddingObjectsFromArray:rows];
    return page;
}

#pragma mark - Options

/// Does something and goes back.
- (PLRow *)option:(NSString *)title icon:(NSString *)icon say:(NSString *)text action:(void (^)(void))action {
    __weak typeof(self) weakSelf = self;
    return [PLRow actionWithTitle:title icon:icon action:^{
        action();
        [weakSelf.navigator pop];
        if (text) [weakSelf.navigator say:text];
    }];
}

- (PLPage *)optionsPageForSong:(PLSong *)song {
    PLPage *page = [[PLPage alloc] init];
    page.isOptions = YES;
    page.title = song.title;
    page.rows = [self optionRowsForSong:song];
    return page;
}

- (NSArray<PLRow *> *)optionRowsForSong:(PLSong *)song {
    __weak typeof(self) weakSelf = self;
    NSMutableArray *rows = [NSMutableArray array];
    [rows addObject:[self option:@"Play next" icon:@"next" say:@"Plays next." action:^{ [Player() playNext:@[ song ]]; }]];
    [rows addObject:[self option:@"Play last" icon:@"queue" say:@"Added to the end." action:^{ [Player() addToEnd:@[ song ]]; }]];
    [rows addObject:[PLRow actionWithTitle:@"Add to a playlist" icon:@"plus" action:^{ [weakSelf.navigator push:[weakSelf pageToAddSong:song]]; }]];
    BOOL isFavourite = [Library() isSong:song inList:PLListFavourites];
    [rows addObject:[self option:isFavourite ? @"No longer a favourite" : @"Favourite" icon:isFavourite ? @"heartFull" : @"heart" say:nil action:^{
        [Library() setSong:song inList:PLListFavourites to:!isFavourite];
        [Store() changed];
    }]];
    if (song.videoID) {
        if ([Store() isOnPhone:song]) {
            [rows addObject:[self option:@"Remove from this phone" icon:@"trash" say:nil action:^{ [Store() removeSavedSong:song]; }]];
        } else {
            [rows addObject:[self option:@"Save to this phone" icon:@"save" say:@"Saving." action:^{ [[PLSaver shared] saveSongs:@[ song ]]; }]];
        }
        [rows addObject:[self option:@"Play similar songs" icon:@"shuffle" say:nil action:^{ [weakSelf playRadioOfSong:song]; }]];
    }
    if (song.albumID) [rows addObject:[self rowToOpen:song.albumID title:@"Go to the album" name:song.album icon:@"songs"]];
    if (song.artistID) [rows addObject:[self rowToOpen:song.artistID title:@"Go to the artist" name:song.artist icon:@"person"]];
    if (song.fileName) {
        [rows addObject:[PLRow actionWithTitle:@"Delete the file" icon:@"trash" action:^{
            [weakSelf.navigator confirm:[NSString stringWithFormat:@"Delete \"%@\" from this phone?", song.title] button:@"Delete" done:^{
                [Store() deleteImportedSong:song];
                [weakSelf.navigator pop];
            }];
        }]];
    }
    return rows;
}

- (PLRow *)rowToOpen:(NSString *)browseID title:(NSString *)title name:(NSString *)name icon:(NSString *)icon {
    YTCard *card = [YTCard cardWithDictionary:@{ @"browseID" : browseID, @"title" : name ?: @"YouTube Music" }];
    __weak typeof(self) weakSelf = self;
    return [PLRow actionWithTitle:title icon:icon action:^{ [weakSelf.navigator push:[weakSelf pageForCard:card]]; }];
}

- (void)playRadioOfSong:(PLSong *)song {
    PLSend(YTRadioRequest(song.videoID), ^(NSData *data, NSError *error) {
        YTMusicPage *page = data ? YTMusicPageFromReply(data, &error) : nil;
        if (!page.songs.count) return [self.navigator say:error.localizedDescription ?: @"YouTube has no similar songs."];
        [Player() playSongs:page.songs startingAt:0 shuffled:NO];
    });
}

- (PLPage *)pageToAddSong:(PLSong *)song {
    PLPage *page = [[PLPage alloc] init];
    page.isOptions = YES;
    page.title = @"Add to a playlist";
    NSMutableArray *rows = [NSMutableArray array];
    void (^leave)(NSString *) = ^(NSString *name) {
        [self.navigator pop];
        [self.navigator pop];
        [self.navigator say:[NSString stringWithFormat:@"Added to %@.", name]];
    };
    for (PLPlaylist *playlist in Library().playlists) {
        [rows addObject:[PLRow actionWithTitle:playlist.name icon:@"lists" action:^{
            [Library() addSongs:@[ song ] toPlaylist:playlist];
            [Store() changed];
            leave(playlist.name);
        }]];
    }
    [rows addObject:[PLRow actionWithTitle:@"New playlist" icon:@"plus" action:^{
        [self makePlaylistWithSongs:@[ song ] done:^{ leave(@"the new playlist"); }];
    }]];
    page.rows = rows;
    return page;
}

- (PLPage *)optionsPageForSongAt:(NSUInteger)index inPlaylist:(PLPlaylist *)playlist {
    PLSong *song = playlist.songs[index];
    NSMutableArray *rows = [NSMutableArray array];
    if (index > 0) {
        [rows addObject:[self option:@"Move up" icon:@"up" say:nil action:^{
            [Library() moveSongFrom:index to:index - 1 inPlaylist:playlist];
            [Store() changed];
        }]];
    }
    if (index + 1 < playlist.songs.count) {
        [rows addObject:[self option:@"Move down" icon:@"down" say:nil action:^{
            [Library() moveSongFrom:index to:index + 1 inPlaylist:playlist];
            [Store() changed];
        }]];
    }
    [rows addObject:[self option:@"Take it out of this playlist" icon:@"trash" say:nil action:^{
        [Library() removeSongAt:index fromPlaylist:playlist];
        [Store() changed];
    }]];
    PLPage *page = [self optionsPageForSong:song];
    page.rows = [page.rows arrayByAddingObjectsFromArray:rows];
    return page;
}

- (PLPage *)optionsPageForPlaylist:(PLPlaylist *)playlist {
    PLPage *page = [[PLPage alloc] init];
    page.isOptions = YES;
    page.title = playlist.name;
    NSMutableArray *online = [NSMutableArray array];
    for (PLSong *song in playlist.songs) {
        if (![Store() isOnPhone:song]) [online addObject:song];
    }
    NSMutableArray *rows = [NSMutableArray array];
    if (online.count) {
        NSString *title = [NSString stringWithFormat:@"Save %@ to this phone", PLCountText(online.count, @"song")];
        [rows addObject:[self option:title icon:@"save" say:@"Saving." action:^{ [[PLSaver shared] saveSongs:online]; }]];
    }
    [rows addObject:[PLRow actionWithTitle:@"Rename" icon:@"pen" action:^{
        [self.navigator askForText:@"Rename the playlist" text:playlist.name placeholder:@"Name" done:^(NSString *name) {
            [Library() renamePlaylist:playlist to:name];
            [Store() changed];
            [self.navigator pop];
        }];
    }]];
    [rows addObject:[PLRow actionWithTitle:@"Delete" icon:@"trash" action:^{
        [self.navigator confirm:[NSString stringWithFormat:@"Delete the playlist \"%@\"? Its songs stay.", playlist.name] button:@"Delete" done:^{
            [Library() deletePlaylist:playlist];
            [Store() changed];
            [self.navigator pop];
        }];
    }]];
    page.rows = rows;
    return page;
}

- (PLPage *)optionsPageForCard:(YTCard *)card {
    PLPage *page = [[PLPage alloc] init];
    page.isOptions = YES;
    page.title = card.title;
    page.rows = @[ [self option:@"Remove from your playlists" icon:@"trash" say:nil action:^{
        [Library() setCard:card kept:NO];
        [Store() changed];
    }] ];
    return page;
}

#pragma mark - Settings

static PLRow *Choice(NSString *title, NSArray<NSString *> *choices, NSInteger chosen, void (^choose)(NSInteger)) {
    PLRow *row = [PLRow rowOfKind:PLRowChoice title:title];
    row.choices = choices;
    row.choice = chosen;
    row.value = choices[chosen];
    row.choose = choose;
    row.action = ^{ choose((chosen + 1) % (NSInteger)choices.count); };
    return row;
}

- (PLPage *)settingsPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"Settings";
    __weak typeof(self) weakSelf = self;
    page.reload = ^(PLPage *page) { page.rows = [weakSelf settingsRows]; };
    page.reload(page);
    return page;
}

- (NSArray<PLRow *> *)settingsRows {
    __weak typeof(self) weakSelf = self;
    PLRow *look = Choice(@"Player", @[ @"Tape", @"Wheel", @"Classic" ], PLSettings.look, ^(NSInteger choice) { PLSettings.look = choice; });
    look.icon = @"look";
    PLRow *colors = Choice(@"Colours", @[ @"Dark", @"Light" ], PLSettings.isLight, ^(NSInteger choice) { PLSettings.isLight = choice == 1; });
    PLRow *similar = Choice(@"After the last song", @[ @"More songs", @"Stop" ], !Player().keepsPlaying, ^(NSInteger choice) {
        Player().keepsPlaying = choice == 0;
        [Store() changed];
    });
    PLRow *equalizer = [PLRow actionWithTitle:@"Equalizer" icon:@"faders" action:^{ [weakSelf.navigator push:[weakSelf equalizerPage]]; }];
    equalizer.value = PLEqualizerPresetOfGains(Player().equalizer);
    PLRow *sleep = [PLRow actionWithTitle:@"Sleep timer" icon:@"clock" action:^{ [weakSelf.navigator push:[weakSelf sleepPage]]; }];
    sleep.value = Player().sleepsAfterSong ? @"After this song"
                  : Player().sleepDate     ? [NSString stringWithFormat:@"%.0f min", ceil(Player().sleepDate.timeIntervalSinceNow / 60)]
                                           : @"Off";
    PLRow *saved = [PLRow actionWithTitle:@"Songs from YouTube" icon:@"save" action:^{ [weakSelf.navigator push:[weakSelf savedPage]]; }];
    NSUInteger waiting = [PLSaver shared].waitingCount;
    saved.value = waiting ? [NSString stringWithFormat:@"%lu to go", (unsigned long)waiting] : PLSizeText([Store() savedSize]);
    PLRow *expiry = [PLRow actionWithTitle:@"App opens until" icon:@"key" action:^{ [weakSelf.navigator push:[weakSelf testPage]]; }];
    expiry.value = [weakSelf expiryTextWithTime:NO];
    PLRow *help = [PLRow actionWithTitle:@"How it works" icon:@"help" action:^{ [weakSelf.navigator push:[weakSelf helpPage]]; }];
    NSArray *fades = @[ @0, @4, @8 ];
    NSUInteger fade = [fades indexOfObject:@(Player().crossfade)];
    PLRow *crossfade = Choice(@"Crossfade", @[ @"Off", @"4 seconds", @"8 seconds" ], fade == NSNotFound ? 0 : (NSInteger)fade, ^(NSInteger choice) {
        Player().crossfade = [fades[(NSUInteger)choice] doubleValue];
        [Store() changed];
    });
    return @[ look, colors, similar, equalizer, crossfade, sleep, saved, expiry, help ];
}

- (PLPage *)equalizerPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"Equalizer";
    page.reload = ^(PLPage *page) {
        NSString *present = PLEqualizerPresetOfGains(Player().equalizer);
        NSMutableArray *rows = [NSMutableArray arrayWithObject:[PLRow rowOfKind:PLRowEqualizer title:@"Faders"]];
        for (NSString *name in PLEqualizerPresets()) {
            BOOL isPresent = [name isEqualToString:present];
            PLRow *row = [PLRow actionWithTitle:name icon:isPresent ? @"check" : @"faders" action:^{
                Player().equalizer = PLEqualizerGainsOfPreset(name);
                [Store() changed];
            }];
            row.value = isPresent ? @"On" : nil;
            [rows addObject:row];
        }
        [rows addObject:[PLRow noteWithText:@"Heard in songs on this phone. A song that comes straight from YouTube plays without it: save it first."]];
        page.rows = rows;
    };
    page.reload(page);
    // After the faders. A setting of the user's own is no preset.
    NSUInteger present = [PLEqualizerPresets() indexOfObject:PLEqualizerPresetOfGains(Player().equalizer)];
    page.selectedRow = present == NSNotFound ? 1 : (NSInteger)present + 1;
    return page;
}

- (PLPage *)sleepPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"Sleep timer";
    NSMutableArray *rows = [NSMutableArray array];
    for (NSNumber *minutes in @[ @15, @30, @45, @60, @90 ]) {
        [rows addObject:[self option:[NSString stringWithFormat:@"%@ minutes", minutes] icon:@"clock" say:nil action:^{
            Player().sleepsAfterSong = NO;
            Player().sleepDate = [NSDate dateWithTimeIntervalSinceNow:minutes.doubleValue * 60];
            [Store() changed];
        }]];
    }
    [rows addObject:[self option:@"After this song" icon:@"songs" say:nil action:^{
        Player().sleepDate = nil;
        Player().sleepsAfterSong = YES;
        [Store() changed];
    }]];
    [rows addObject:[self option:@"Off" icon:@"close" say:nil action:^{
        Player().sleepDate = nil;
        Player().sleepsAfterSong = NO;
        [Store() changed];
    }]];
    page.rows = rows;
    return page;
}

- (PLPage *)savedPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"Songs from YouTube";
    page.reload = ^(PLPage *page) {
        PLSaver *saver = [PLSaver shared];
        NSArray<PLSong *> *songs = [Library() songsInList:PLListSaved];
        NSMutableArray *rows = [NSMutableArray array];
        if (saver.song) {
            PLRow *row = [PLRow rowOfKind:PLRowSong title:saver.song.title];
            row.song = saver.song;
            row.detail = saver.waitingCount > 1 ? [NSString stringWithFormat:@"%lu more after it", (unsigned long)saver.waitingCount - 1] : @"Saving";
            row.value = [NSString stringWithFormat:@"%.0f%%", saver.progress * 100];
            [rows addObject:row];
            [rows addObject:[PLRow actionWithTitle:@"Stop saving" icon:@"close" action:^{ [saver cancel]; }]];
        }
        if (saver.problem) [rows addObject:[PLRow noteWithText:[@"Not saved. " stringByAppendingString:saver.problem]]];
        if (songs.count) {
            [rows addObject:[self rowForList:PLListSaved title:@"Saved from YouTube"]];
            [rows addObject:[PLRow actionWithTitle:[NSString stringWithFormat:@"Remove all (%@)", PLSizeText([Store() savedSize])] icon:@"trash" action:^{
                [self.navigator confirm:@"Remove all songs from YouTube from this phone?" button:@"Remove" done:^{
                    for (PLSong *song in [Library() songsInList:PLListSaved]) [Store() removeSavedSong:song];
                }];
            }]];
        }
        if (!rows.count) [rows addObject:[PLRow noteWithText:@"Songs you save from YouTube Music play without the internet. Find some in Search."]];
        page.rows = rows;
    };
    page.reload(page);
    return page;
}

- (NSString *)expiryTextWithTime:(BOOL)withTime {
    NSString *profile = [[NSBundle mainBundle] pathForResource:@"embedded" ofType:@"mobileprovision"];
    NSDate *expiry = PLExpiryFromProfile([NSData dataWithContentsOfFile:profile ?: @""]);
    if (!expiry) return @"Not known";
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    [formatter setLocalizedDateFormatFromTemplate:withTime ? @"EEEE d MMMM jj:mm" : @"d MMMM"];
    return [formatter stringFromDate:expiry];
}

/// The answers to the questions of milestone M0.
- (PLPage *)testPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"This app";
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    [formatter setLocalizedDateFormatFromTemplate:@"d MMMM jj:mm"];
    page.reload = ^(PLPage *page) {
        page.rows = @[
            [PLRow noteWithText:[NSString stringWithFormat:@"Opens until: %@. Install it again before then, without deleting it. Your lists and saved songs stay.",
                                                           [self expiryTextWithTime:YES]]],
            [PLRow noteWithText:[NSString stringWithFormat:@"Version %@. Its files are from %@; opened %ld times.",
                                                           [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"],
                                                           [formatter stringFromDate:[defaults objectForKey:@"firstOpened"] ?: [NSDate date]],
                                                           (long)[defaults integerForKey:@"timesOpened"]]],
            [PLRow noteWithText:[@"Music app: " stringByAppendingString:Store().musicAppText]],
            [PLRow actionWithTitle:@"Read the Music app again" icon:@"repeat" action:^{ [Store() read]; }],
            [PLRow actionWithTitle:@"Send the report" icon:@"share" action:^{ [self.navigator shareFile:PLReportURL()]; }],
            [PLRow noteWithText:@"The report says how each song played. It holds titles, but no addresses."],
        ];
    };
    page.reload(page);
    return page;
}

- (PLPage *)helpPage {
    PLPage *page = [[PLPage alloc] init];
    page.title = @"How it works";
    page.rows = @[
        [PLRow noteWithText:@"Hold a song for more: play it next, add it to a playlist, save it."],
        [PLRow noteWithText:@"Your songs come from the Music app. You can also open sound files with this app, or copy them over USB."],
        [PLRow noteWithText:@"Search finds songs on this phone and on YouTube Music. A tick means that the song is on the phone and plays without the internet."],
        [PLRow noteWithText:@"Paste a YouTube link into Search to open it."],
        [PLRow noteWithText:@"Wheel and Classic: turn to move, press the middle to choose, press Menu to go back. While a song plays, turning changes the volume, and the middle shows the lyrics."],
        [PLRow noteWithText:@"Lyrics come from the song itself or from lrclib.net, and stay on the phone. Tap a line to go there."],
    ];
    return page;
}

@end
