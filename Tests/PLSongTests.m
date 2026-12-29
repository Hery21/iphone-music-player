#import "PLSong.h"
#import "PLSorting.h"
#import "YTTest.h"

static PLSong *Song(NSString *title, NSString *artist, NSString *album) {
    PLSong *song = PLSongMake(@"phone", title, title, artist);
    song.album = album;
    return song;
}

static NSString *Titles(NSArray *songs) {
    return [[songs valueForKey:@"title"] componentsJoinedByString:@"|"];
}

static void KnowsWhereItIs(void) {
    PLSong *song = PLSongMake(@"youtube", @"a:b", @"T", nil);
    YTAssertEqual([song videoID], @"a:b");
    YTAssertEqual([song fileName], nil);
    YTAssertEqual([PLSongMake(@"file", @"x.mp3", @"T", nil) fileName], @"x.mp3");
}

static void SurvivesTheLibraryFile(void) {
    PLSong *song = Song(@"T", @"A", @"B");
    song.duration = 12.5;
    song.loudness = -2;
    song.imageURL = @"https://i.test/1";
    PLSong *read = [PLSong songWithDictionary:[song dictionary]];
    YTAssertEqual(read, song);
    YTAssertEqual([read dictionary], [song dictionary]);
    YTAssertEqual([PLSong songWithDictionary:@{ @"title" : @"T" }], nil);
    YTAssertEqual([PLSong songWithDictionary:(NSDictionary *)@"oops"], nil);
}

static void SortsByTitle(void) {
    NSArray *songs = @[ Song(@"\"Heroes\"", nil, nil), Song(@"99", nil, nil), Song(@"The Ant", nil, nil), Song(@"\u00c9t\u00e9", nil, nil),
                        Song(@"bee", nil, nil), Song(@"Therapy", nil, nil), Song(@"\u66f2", nil, nil) ];
    YTAssertEqual(Titles(PLSongsByTitle(songs)), @"The Ant|bee|\u00c9t\u00e9|\"Heroes\"|Therapy|99|\u66f2");
    YTAssertEqual(PLSectionOfName(@"The Ant"), @"A");
    YTAssertEqual(PLSectionOfName(@"\u00c9t\u00e9"), @"E");
    YTAssertEqual(PLSectionOfName(@"99"), @"#");
    YTAssertEqual(PLSectionOfName(@""), @"#");
    YTAssertEqual(PLSongsByTitle(@[]), @[]);
}

static void GroupsAlbumsAndArtists(void) {
    NSArray *songs = @[ Song(@"2", @"Zed", @"Mix"), Song(@"1", @"Ann", @"mix"), Song(@"3", @"Ann", @"Alone"), Song(@"4", nil, nil) ];
    NSArray *albums = PLAlbumsOfSongs(songs);
    NSArray *names = @[ @"Alone", @"Mix" ], *details = @[ @"Ann", @"Several artists" ];
    YTAssertEqual([albums valueForKey:@"name"], names);
    YTAssertEqual([albums valueForKey:@"detail"], details);
    YTAssertEqual(Titles([[albums lastObject] songs]), @"2|1");
    YTAssertEqual(Titles([[PLArtistsOfSongs(songs) objectAtIndex:0] songs]), @"1|3");
}

static void FindsSongs(void) {
    NSArray *songs = @[ Song(@"Caf\u00e9", @"Ann", @"One"), Song(@"Sea", @"Bob", nil) ];
    YTAssertEqual(Titles(PLSongsMatching(songs, @" ANN cafe ")), @"Caf\u00e9");
    YTAssertEqual(Titles(PLSongsMatching(songs, @"ann sea")), @"");
    YTAssertEqual(Titles(PLSongsMatching(songs, @" ")), @"Caf\u00e9|Sea");
}

static void DrawsRandomSongs(void) {
    NSArray *songs = @[ Song(@"a", nil, nil), Song(@"b", nil, nil), Song(@"c", nil, nil), Song(@"d", nil, nil) ];
    PLSong *present = [songs objectAtIndex:1];
    NSMutableSet *orders = [NSMutableSet set];
    for (int i = 0; i < 100; i++) {
        NSArray *drawn = PLRandomSongs(songs, present, 2);
        YTAssert([drawn count] == 2 && ![drawn containsObject:present]);
        YTAssert(![[drawn objectAtIndex:0] isEqual:[drawn objectAtIndex:1]]);
        [orders addObject:Titles(drawn)];
    }
    YTAssert([orders count] == 6);
    YTAssert([PLRandomSongs(songs, present, 25) count] == 3);
    YTAssertEqual(PLRandomSongs(@[], nil, 5), @[]);
    YTAssertEqual(PLRandomSongs(@[ present ], present, 5), @[]);
}

void YTRunSongTests(void) {
    DrawsRandomSongs();
    KnowsWhereItIs();
    SurvivesTheLibraryFile();
    SortsByTitle();
    GroupsAlbumsAndArtists();
    FindsSongs();
}
