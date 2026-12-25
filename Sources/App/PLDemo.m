// Draws every screen with made-up songs and saves pictures of them. Only in the simulator: see tools/simulator.sh.
#if PL_DEMO

#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>

#import "PLLibrary.h"
#import "PLLyrics.h"
#import "PLPlayer.h"
#import "PLReport.h"
#import "PLRootViewController.h"
#import "PLSaver.h"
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

/// Waits until something is true. Notes in the report whether it became true in time.
static void Expect(NSString *what, NSTimeInterval seconds, BOOL (^isTrue)(void), void (^then)(void)) {
    if (isTrue() || seconds <= 0) {
        PLLog(@"%@: %@", isTrue() ? @"PASSED" : @"FAILED", what);
        return then();
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ Expect(what, seconds - 0.25, isTrue, then); });
}

/// Plays, saves and moves within real sound, from the files and the server that tools/simulator.sh made.
static void RunSoundTest(void) {
    PLPlayer *player = [PLPlayer shared];
    PLStore *store = [PLStore shared];
    [player stopPretending];
    player.keepsPlaying = NO;
    PLSong *file = PLSongMake(@"file", @"short.m4a", @"A file", nil), *stream = PLSongMake(@"youtube", @"local", @"A stream", nil);
    PLSong *missing = PLSongMake(@"file", @"missing.m4a", @"A missing file", nil);
    BOOL (^isPlaying)(PLSong *, double) = ^BOOL(PLSong *song, double position) { return [player.song isEqual:song] && player.position > position; };

    void (^testSaving)(void) = ^{
        [player pause];
        [[PLSaver shared] saveSongs:@[ stream ]];
        Expect(@"the stream is saved", 20, ^BOOL { return [store isOnPhone:stream]; }, ^{
            [player playSongs:@[ stream ] startingAt:0 shuffled:NO];
            Expect(@"the saved song plays from the phone", 15, ^BOOL { return isPlaying(stream, 1) && fabs(player.duration - 20) < 1; }, ^{
                [player seekTo:16];
                Expect(@"it goes on where the user moved to", 10, ^BOOL { return isPlaying(stream, 17); }, ^{
                    Expect(@"the queue ends", 15, ^BOOL { return !player.song && !player.isPlaying; }, ^{ PLLog(@"DONE"); });
                });
            });
        });
    };
    [player playSongs:@[ file, missing, stream ] startingAt:0 shuffled:NO];
    Expect(@"a file plays", 15, ^BOOL { return isPlaying(file, 0.5); }, ^{
        Expect(@"the next song follows, past one that is missing", 20, ^BOOL { return isPlaying(stream, 2); }, ^{
            [player seekTo:12];
            Expect(@"moving within a stream", 15, ^BOOL { return isPlaying(stream, 13); }, testSaving);
        });
    });
}

/// Uses the app as a band does: with its three buttons, and seeing only the title.
static void RunBandTest(void) {
    PLPlayer *player = [PLPlayer shared];
    PLStore *store = [PLStore shared];
    [player stopPretending];
    PLSettings.bandLyrics = PLSettings.bandLists = YES;
    PLSong *file = PLSongMake(@"file", @"short.m4a", @"A file", @"Ann"), *stream = PLSongMake(@"youtube", @"local", @"A stream", nil);
    [store.library addPlaylistNamed:@"Band" songs:@[ file, stream ]];
    NSURL *lyrics = [[store folderNamed:@"Lyrics"] URLByAppendingPathComponent:@"file%3Ashort%2Em4a.lrc"];
    [@"[00:00.00]First words\n[00:02.00]Second words" writeToURL:lyrics atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    BOOL (^shows)(NSString *) = ^BOOL(NSString *title) {
        return [[MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo[MPMediaItemPropertyTitle] isEqual:title];
    };
    [player playSongs:@[ file ] startingAt:0 shuffled:NO];
    Expect(@"the band shows the words", 15, ^BOOL { return shows(@"First words"); }, ^{
        Expect(@"the band shows the next words", 5, ^BOOL { return shows(@"Second words"); }, ^{
            [player pause];
            Expect(@"the band shows the song when paused", 2, ^BOOL { return shows(@"A file"); }, ^{
                [player remoteMoveBy:1];
                for (NSUInteger i = 0; i < 20 && !shows(@"Band"); i++) [player remoteMoveBy:1];
                Expect(@"the band finds a playlist", 0, ^BOOL { return shows(@"Band"); }, ^{
                    [player remotePlay];
                    Expect(@"the band shows its first song", 0, ^BOOL { return shows(@"1/2 A file") && !player.isPlaying; }, ^{
                        [player remoteMoveBy:1];
                        [player remotePlay];
                        Expect(@"the band plays the song it chose", 15, ^BOOL { return [player.song isEqual:stream] && player.position > 0.5 && shows(@"A stream"); }, ^{
                            PLSettings.bandLyrics = PLSettings.bandLists = NO;
                            RunSoundTest();
                        });
                    });
                });
            });
        });
    });
}

/// Does the steps one after the other, with time for UIKit to draw in between.
static void Run(NSMutableArray<void (^)(void)> *steps) {
    if (!steps.count) return RunBandTest();
    void (^step)(void) = steps.firstObject;
    [steps removeObjectAtIndex:0];
    step();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ Run(steps); });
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
    for (NSUInteger look = 0; look < 3; look++) {
        for (NSUInteger light = 0; light < 2; light++) {
            NSString *prefix = [NSString stringWithFormat:@"%@-%@", @[ @"tape", @"wheel", @"classic" ][look], light ? @"light" : @"dark"];
            NSString * (^named)(NSString *) = ^NSString *(NSString *name) { return [NSString stringWithFormat:@"%@-%@", prefix, name]; };
            [steps addObject:^{
                PLSettings.isLight = light == 1;
                PLSettings.look = (PLLookKind)look;
            }];
            if (look == PLLookClassic) shoot(named(@"0-menu"), ^{ [root openMenu]; });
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
    // The whole screen, on a phone with a notch.
    [steps addObject:^{ window.frame = UIScreen.mainScreen.bounds; }];
    for (NSUInteger look = 0; look < 3; look++) {
        [steps addObject:^{ PLSettings.look = (PLLookKind)look; }];
        shoot([NSString stringWithFormat:@"tall-%lu-settings", (unsigned long)look], ^{ [root selectTab:3]; });
        shoot([NSString stringWithFormat:@"tall-%lu-playing", (unsigned long)look], ^{ root.screen = PLScreenNowPlaying; });
        [steps addObject:^{ root.screen = PLScreenPage; }];
    }
    Run(steps);
}

#endif
