// Draws every screen with made-up songs and saves pictures of them. Only in the simulator: see tools/simulator.sh.
#if PL_DEMO

#import <UIKit/UIKit.h>

#import "PLLibrary.h"
#import "PLLyrics.h"
#import "PLPlayer.h"
#import "PLReport.h"
#import "PLRootViewController.h"
#import "PLSettings.h"
#import "PLSong.h"
#import "PLStore.h"

static NSArray<PLSong *> *DemoSongs(void) {
    NSArray *names = @[
        @[ @"Afterglow Avenue", @"June Atlas", @"Glass Elevator", @232 ], @[ @"Blue Hour Radio", @"Mira Vale", @"Late Trains", @250 ],
        @[ @"Coastline", @"Lantern Society", @"Coastline", @207 ], @[ @"Dial Tone", @"Ozu Park", @"Dial Tone", @178 ],
        @[ @"Every Other Sunday", @"Mira Vale", @"Late Trains", @284 ], @[ @"Fern & Static", @"Low Harbour", @"Moss", @213 ],
        @[ @"Glass Elevator", @"June Atlas", @"Glass Elevator", @306 ],
        @[ @"The Unreasonably Long Name of a Song That Never Ends", @"An Orchestra With a Long Name & Friends", @"Long", @3723 ]
    ];
    NSMutableArray *songs = [NSMutableArray array];
    for (NSUInteger i = 0; i < 64; i++) {
        NSArray *name = names[i % names.count];
        // Many songs under many letters, so that the letters at the side show.
        NSString *title = i < names.count ? name[0] : [NSString stringWithFormat:@"%c%@ %lu", (char)('A' + i % 26), [@"ndante" substringFromIndex:i % 3], (unsigned long)i];
        PLSong *song = PLSongMake(@"phone", [NSString stringWithFormat:@"%lu", (unsigned long)i], title, name[1]);
        song.album = name[2];
        song.duration = [name[3] doubleValue];
        [songs addObject:song];
    }
    return songs;
}

static void Picture(UIWindow *window, NSString *name) {
    [window layoutIfNeeded];
    UIGraphicsBeginImageContextWithOptions(window.bounds.size, YES, 2);
    [window drawViewHierarchyInRect:window.bounds afterScreenUpdates:YES];
    NSData *data = UIImagePNGRepresentation(UIGraphicsGetImageFromCurrentImageContext());
    UIGraphicsEndImageContext();
    NSURL *folder = [PLReportURL() URLByDeletingLastPathComponent];
    [data writeToURL:[folder URLByAppendingPathComponent:[name stringByAppendingString:@".png"]] atomically:YES];
}

/// Does the steps one after the other, with time for UIKit to draw in between.
static void Run(NSMutableArray<void (^)(void)> *steps) {
    if (!steps.count) return PLLog(@"DONE");
    void (^step)(void) = steps.firstObject;
    [steps removeObjectAtIndex:0];
    step();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ Run(steps); });
}

void PLRunDemo(UIWindow *window) {
    window.frame = CGRectMake(0, 0, 320, 568); // An iPhone 5s.
    NSArray<PLSong *> *songs = DemoSongs();
    PLStore *store = [PLStore shared];
    PLLibrary *library = store.library;
    [store useDemoSongs:songs];
    if (!library.playlists.count) {
        NSArray *names = @[ @"Late train home", @"Rainy desk", @"Karaoke with Dad", @"Sunday cooking", @"Gym, reluctantly" ];
        for (NSUInteger i = 0; i < names.count; i++) [library addPlaylistNamed:names[i] songs:[songs subarrayWithRange:NSMakeRange(i, 24 - 4 * i)]];
        PLSong *online = PLSongMake(@"youtube", @"demo", @"Northern Exit", @"Low Harbour");
        online.duration = 226;
        [library addSongs:@[ online ] toPlaylist:library.playlists[4]];
        [library moveSongFrom:[library.playlists[4] songs].count - 1 to:1 inPlaylist:library.playlists[4]];
    }
    PLSettings.look = PLLookTape;
    PLSettings.isLight = NO;
    PLRootViewController *root = [[PLRootViewController alloc] init];
    window.rootViewController = root;
    [window makeKeyAndVisible];
    [[PLPlayer shared] pretendToPlay:songs at:96];
    NSArray *lyrics = PLLyricsFromText(@"[00:80.00]The kettle sings in minor keys\n[00:88.00]Your window leaks a yellow light\n[00:94.00]We tune the dial to blue hour radio\n"
                                       @"[01:41.00]and let the static say goodnight\n[01:48.00]\n[01:52.00]Nobody asks us where we go\n[01:58.00]The city hums it back to me");

    NSMutableArray *steps = [NSMutableArray array];
    void (^shoot)(NSString *, void (^)(void)) = ^(NSString *name, void (^prepare)(void)) {
        [steps addObject:prepare];
        [steps addObject:^{ Picture(window, name); }];
    };
    for (NSUInteger look = 0; look < 2; look++) {
        for (NSUInteger light = 0; light < 2; light++) {
            NSString *prefix = [NSString stringWithFormat:@"%@-%@", look ? @"wheel" : @"tape", light ? @"light" : @"dark"];
            NSString * (^named)(NSString *) = ^NSString *(NSString *name) { return [NSString stringWithFormat:@"%@-%@", prefix, name]; };
            [steps addObject:^{
                PLSettings.isLight = light == 1;
                PLSettings.look = look ? PLLookWheel : PLLookTape;
            }];
            shoot(named(@"1-songs"), ^{ [root selectTab:0]; });
            shoot(named(@"2-albums"), ^{ root.page.changeFilter(1); });
            [steps addObject:^{ root.page.changeFilter(0); }];
            shoot(named(@"3-playlists"), ^{ [root selectTab:1]; });
            shoot(named(@"4-open"), ^{ root.page.rows[4].action(); });
            shoot(named(@"5-options"), ^{ root.page.rows[1].holdAction(); });
            [steps addObject:^{ [root selectTab:1]; }];
            shoot(named(@"6-search"), ^{ [root selectTab:2]; });
            shoot(named(@"7-found"), ^{ root.page.changeQuery(@"mira", NO); });
            [steps addObject:^{ root.page.changeQuery(@"", NO); }];
            shoot(named(@"8-settings"), ^{ [root selectTab:3]; });
            shoot(named(@"9-help"), ^{ root.page.rows.lastObject.action(); });
            shoot(named(@"a-playing"), ^{
                root.screen = PLScreenNowPlaying;
                [root showLyrics:lyrics];
            });
            shoot(named(@"b-lyrics"), ^{ root.screen = PLScreenLyrics; });
            shoot(named(@"c-queue"), ^{ [root openQueue]; });
            [steps addObject:^{
                root.screen = PLScreenPage;
                [root selectTab:3];
            }];
        }
    }
    Run(steps);
}

#endif
