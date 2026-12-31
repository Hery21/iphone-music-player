// Draws every screen with made-up songs and saves pictures of them. Only in the simulator: see tools/simulator.sh.
#if PL_DEMO

#import <UIKit/UIKit.h>

#import "PLEqualizer.h"
#import "PLEqualizerTap.h"
#import "PLLibrary.h"
#import "PLLook.h"
#import "PLLyrics.h"
#import "PLPictures.h"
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
static void RunSoundTest(PLRootViewController *root) {
    PLPlayer *player = [PLPlayer shared];
    PLStore *store = [PLStore shared];
    [player stopPretending];
    player.keepsPlaying = NO;
    player.crossfade = 0;
    PLSong *file = PLSongMake(@"file", @"short.m4a", @"A file", nil), *stream = PLSongMake(@"youtube", @"local", @"A stream", nil);
    PLSong *flac = PLSongMake(@"file", @"short-flac.flac", @"FLAC", nil), *alac = PLSongMake(@"file", @"short-alac.m4a", @"ALAC", nil);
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
                    Expect(@"the queue ends", 15, ^BOOL { return !player.song && !player.isPlaying; }, ^{
                        // The only sound that is long enough, 20 seconds, twice.
                        player.crossfade = 4;
                        [player playSongs:@[ stream, stream ] startingAt:0 shuffled:NO];
                        Expect(@"a song before a fade plays", 10, ^BOOL { return isPlaying(stream, 1); }, ^{
                            [player seekTo:14];
                            Expect(@"it fades into the next, with both to be heard", 10, ^BOOL { return player.isFading && !player.queue.upcomingItems.count && player.position < 5; }, ^{
                                Expect(@"then the next one plays alone", 10, ^BOOL { return isPlaying(stream, 4) && !player.isFading; }, ^{
                                    [player pause];
                                    PLLog(@"DONE");
                                });
                            });
                        });
                    });
                });
            });
        });
    };
    void (^testStream)(void) = ^{
        [player playSongs:@[ file, missing, stream ] startingAt:0 shuffled:NO];
        Expect(@"a file plays", 15, ^BOOL { return isPlaying(file, 0.5); }, ^{
            Expect(@"the next song follows, past one that is missing", 20, ^BOOL { return isPlaying(stream, 2) && [player.quality isEqualToString:@"AAC 128 kbps"]; }, ^{
                [player seekTo:12];
                Expect(@"moving within a stream", 15, ^BOOL { return isPlaying(stream, 13); }, testSaving);
            });
        });
    };
    // Fetching what follows once crashed the app now and then (0.1.0 to 0.9.1). tools/simulator.sh makes iOS spoil freed memory, so
    // that such a fault shows each time.
    [root selectTab:2];
    root.page.changeQuery(@"test", YES);
    NSString *lossless = @"Lossless 16-bit/44.1 kHz";
    Expect(@"a search shows its second part when its end is in sight", 15, ^BOOL {
        return [[root.page.rows valueForKey:@"title"] containsObject:@"Found 25"] && !root.page.loadMore;
    }, ^{
    [player playSongs:@[ flac, alac, file ] startingAt:0 shuffled:NO];
    Expect(@"FLAC plays and is called lossless", 10, ^BOOL { return isPlaying(flac, 0.5) && [player.quality isEqualToString:lossless]; }, ^{
        [player next];
        Expect(@"so is Apple Lossless", 10, ^BOOL { return isPlaying(alac, 0.5) && [player.quality isEqualToString:lossless]; }, ^{
            [player next];
            long before = PLTapSampleCount();
            Expect(@"AAC is called AAC, and goes through the equalizer", 10, ^BOOL {
                return isPlaying(file, 0.5) && [player.quality hasPrefix:@"AAC "] && PLTapSampleCount() > before + 10000;
            }, ^{
                player.equalizer = PLEqualizerGainsOfPreset(@"Off");
                testStream();
            });
        });
    });
    });
}

/// Does the steps one after the other, with time for UIKit to draw in between.
static void Run(NSMutableArray<void (^)(void)> *steps, PLRootViewController *root) {
    if (!steps.count) return RunSoundTest(root);
    void (^step)(void) = steps.firstObject;
    [steps removeObjectAtIndex:0];
    step();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ Run(steps, root); });
}

void PLRunDemo(UIWindow *window) {
    // How large the app may be on this phone, to see whether iOS puts bars around it.
    PLLog(@"The screen is %@, the phone's own %@", NSStringFromCGSize(UIScreen.mainScreen.bounds.size), NSStringFromCGSize(UIScreen.mainScreen.nativeBounds.size));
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
    [PLPlayer shared].equalizer = PLEqualizerGainsOfPreset(@"Rock");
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
            shoot(named(@"2-covers"), ^{
                PLDemoCover = nil;
                root.page.selectedRow = 0;
                root.page.changeFilter(3);
                root.page.selectedRow = 3;
                [root.childViewControllers.firstObject performSelector:@selector(pageDidChange)];
            });
            [steps addObject:^{ root.page.changeFilter(0); }];
            shoot(named(@"3-playlists"), ^{ [root selectTab:1]; });
            shoot(named(@"4-open"), ^{ root.page.rows[4].action(); });
            shoot(named(@"5-options"), ^{ root.page.rows[1].holdAction(); });
            [steps addObject:^{ [root selectTab:1]; }];
            shoot(named(@"6-search"), ^{ [root selectTab:2]; });
            shoot(named(@"7-found"), ^{ root.page.changeQuery(@"mira", NO); });
            [steps addObject:^{
                // The filters can be moved sideways only.
                NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:root.view];
                while (views.count) {
                    UIView *view = views.lastObject;
                    [views removeLastObject];
                    [views addObjectsFromArray:view.subviews];
                    if (![view isKindOfClass:[PLFilterBar class]] || view.hidden) continue;
                    UIScrollView *bar = (UIScrollView *)view;
                    BOOL isStill = bar.contentSize.height <= bar.bounds.size.height && bar.contentOffset.y == 0 && bar.bounds.size.height >= 30;
                    if (!isStill) PLLog(@"FAILED: the filters of %@ can be dragged up and down", prefix);
                }
            }];
            [steps addObject:^{ root.page.changeQuery(@"", NO); }];
            shoot(named(@"8-settings"), ^{ [root selectTab:3]; });
            shoot(named(@"9-equalizer"), ^{ root.page.rows[3].action(); });
            shoot(named(@"a-playing"), ^{
                root.screen = PLScreenNowPlaying;
                [root showLyrics:lyrics];
            });
            if (look == PLLookTape) {
                // With a cover, in place of the cassette.
                shoot(named(@"a-playing-cover"), ^{
                    PLDemoCover = PLSunset(2, 400);
                    [[PLPlayer shared] pretendToPlay:songs at:96];
                    root.screen = PLScreenPage;
                    [root.childViewControllers.firstObject setValue:nil forKey:@"coverSong"];
                    root.screen = PLScreenNowPlaying;
                    [[NSNotificationCenter defaultCenter] postNotificationName:PLPlayerDidChange object:nil];
                });
            }
            if (look == PLLookTape) {
                shoot(named(@"a-playing-next"), ^{ [root.childViewControllers.firstObject setValue:@YES forKey:@"isExpanded"]; [root.childViewControllers.firstObject.view setNeedsLayout]; });
                shoot(named(@"a-playing-options"), ^{ [root upNextPage].rows[0].holdAction(); });
                [steps addObject:^{
                    [root closeSheet];
                    [root.childViewControllers.firstObject setValue:@NO forKey:@"isExpanded"];
                }];
            }
            if (look == PLLookTape) {
                // Once made the app crash: the list below has a note and no song.
                shoot(named(@"a-playing-last"), ^{ [[PLPlayer shared] pretendToPlay:@[ songs[1] ] at:96]; });
                [steps addObject:^{ [[PLPlayer shared] pretendToPlay:songs at:96]; }];
            }
            shoot(named(@"b-lyrics"), ^{ root.screen = PLScreenLyrics; });
            shoot(named(@"c-queue"), ^{ [root openQueue]; });
            [steps addObject:^{
                root.screen = PLScreenPage;
                [root selectTab:3];
                PLDemoCover = look == PLLookClassic && light ? PLSunset(2, 400) : nil;
            }];
        }
    }
    // From here on, songs have covers.
    // The larger phones, each look once: iPhone 7 Plus and iPhone 13 Pro Max.
    NSArray *phones = @[ @[ @"7plus", @414, @736, @20, @0 ], @[ @"13promax", @428, @926, @47, @34 ] ];
    for (NSArray *phone in phones) {
        for (NSUInteger look = 0; look < 3; look++) {
            NSString * (^named)(NSString *) = ^NSString *(NSString *name) { return [NSString stringWithFormat:@"%@-%lu-%@", phone[0], (unsigned long)look, name]; };
            [steps addObject:^{
                PLDemoInsets = UIEdgeInsetsMake([phone[3] doubleValue], 0, [phone[4] doubleValue], 0);
                window.frame = CGRectMake(0, 0, [phone[1] doubleValue], [phone[2] doubleValue]);
                PLSettings.isLight = NO;
                PLSettings.look = (PLLookKind)look;
            }];
            shoot(named(@"1-songs"), ^{ look == PLLookClassic ? [root openMenu] : [root selectTab:0]; });
            shoot(named(@"2-equalizer"), ^{
                [root selectTab:3];
                [root selectTab:3]; // Again, to leave the page that was open.
                root.page.rows[3].action();
            });
            shoot(named(@"3-playing"), ^{
                root.screen = PLScreenNowPlaying;
                [root showLyrics:lyrics];
            });
            shoot(named(@"4-lyrics"), ^{ root.screen = PLScreenLyrics; });
            [steps addObject:^{ root.screen = PLScreenPage; }];
        }
    }
    Run(steps, root);
}

#endif
