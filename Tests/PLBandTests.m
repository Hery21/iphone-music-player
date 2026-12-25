#import "PLBand.h"
#import "PLLyrics.h"
#import "PLSong.h"
#import "PLSorting.h"
#import "YTTest.h"

static PLGroup* List(NSString* name, NSArray* titles)
{
    PLGroup* list = [[PLGroup alloc] init];
    NSMutableArray* songs = [NSMutableArray array];
    for (NSString* title in titles)
        [songs addObject:PLSongMake(@"phone", title, title, @"Ann")];
    list.name = name;
    list.songs = songs;
    return list;
}

static PLBandMenu* Menu(void)
{
    return [[PLBandMenu alloc] initWithLists:@[
        List(@"Favourites", @[ @"One", @"Two", @"Three" ]), List(@"Empty", @[]), List(@"Party", @[ @"Four" ])
    ]];
}

static void WalksThroughLists(void)
{
    PLBandMenu* menu = Menu();
    YTAssertEqual([menu title], @"Favourites");
    YTAssertEqual([menu detail], @"3 songs");
    [menu moveBy:1];
    YTAssertEqual([menu title], @"Party"); // Not the empty one.
    YTAssertEqual([menu detail], @"1 song");
    [menu moveBy:1];
    YTAssertEqual([menu title], @"Favourites");
    [menu moveBy:-1];
    YTAssertEqual([menu title], @"Party");
}

static void ChoosesASong(void)
{
    PLBandMenu* menu = Menu();
    YTAssert(![menu choose]); // Opens the list.
    YTAssertEqual([menu title], @"1/3 One");
    YTAssertEqual([menu detail], @"Ann");
    [menu moveBy:1];
    YTAssertEqual([menu title], @"2/3 Two");
    YTAssert([menu choose]);
    YTAssert([menu songIndex] == 1);
    YTAssertEqual([[[[menu list] songs] objectAtIndex:1] title], @"Two");
}

static void GoesBackToTheLists(void)
{
    PLBandMenu* menu = Menu();
    [menu moveBy:1];
    [menu choose];
    [menu moveBy:-1]; // From the first song.
    YTAssertEqual([menu title], @"< Lists");
    [menu moveBy:-1]; // Round to the last song.
    YTAssertEqual([menu title], @"1/1 Four");
    [menu moveBy:1];
    YTAssert(![menu choose]);
    YTAssertEqual([menu title], @"Party");
}

static void NeedsSongs(void)
{
    YTAssert([[PLBandMenu alloc] initWithLists:@[ List(@"Empty", @[]) ]] == nil);
    YTAssert([[PLBandMenu alloc] initWithLists:nil] == nil);
}

static NSString* Words(NSString* lyrics, double time) { return PLBandLyrics(PLLyricsFromText(lyrics), time); }

static void ShowsTheLineBeingSung(void)
{
    NSString* lyrics = @"[00:10.00]First line\n[00:20.00]Second line\n[00:30.00]\n[00:40.00]Last";
    YTAssertEqual(Words(lyrics, 5), nil);
    YTAssertEqual(Words(lyrics, 12), @"First line");
    YTAssertEqual(Words(lyrics, 20), @"Second line");
    YTAssertEqual(Words(lyrics, 35), nil); // Only music.
    YTAssertEqual(Words(lyrics, 500), @"Last");
    YTAssertEqual(Words(@"no\ntimes", 5), nil);
    YTAssertEqual(Words(nil, 5), nil);
}

static void ShowsLongLinesInPieces(void)
{
    NSString* lyrics = @"[00:10.00]I have been walking down this road since you went away\n[00:16.00]Next";
    YTAssertEqual(Words(lyrics, 10), @"I have been walking down");
    YTAssertEqual(Words(lyrics, 12.5), @"this road since you went");
    YTAssertEqual(Words(lyrics, 15.9), @"away");
    // The last line has no end, so it does not hang on its first piece.
    YTAssertEqual(Words(@"[00:10.00]I have been walking down this road", 13.5), @"this road");
    // Too quick to read in pieces.
    YTAssertEqual(Words(@"[00:10.00]I have been walking down this road\n[00:11.00]Next", 10.9),
        @"I have been walking down this road");
}

static void CutsChineseByWidth(void)
{
    NSString* lyrics = @"[00:10.00]"
                       @"\u6708\u4eae\u4ee3\u8868\u6211\u7684\u5fc3\u4f60\u95ee\u6211\u7231\u4f60\u6709\u591a"
                       @"\u6df1\n[00:20.00]Next";
    YTAssertEqual(
        Words(lyrics, 10), @"\u6708\u4eae\u4ee3\u8868\u6211\u7684\u5fc3\u4f60\u95ee\u6211\u7231\u4f60");
    YTAssertEqual(Words(lyrics, 19), @"\u6709\u591a\u6df1");
}

void YTRunBandTests(void)
{
    WalksThroughLists();
    ChoosesASong();
    GoesBackToTheLists();
    NeedsSongs();
    ShowsTheLineBeingSung();
    ShowsLongLinesInPieces();
    CutsChineseByWidth();
}
