#include <math.h>

#import "PLFade.h"
#import "PLMotion.h"
#import "PLSong.h"
#import "YTTest.h"

static PLSong *Song(NSString *title, NSString *album, double duration) {
    PLSong *song = PLSongMake(@"phone", title, title, nil);
    song.album = album;
    song.duration = duration;
    return song;
}

static void FadesFitTheSongs(void) {
    PLSong *a = Song(@"a", @"One", 200), *b = Song(@"b", @"Two", 180), *brief = Song(@"c", nil, 6), *unknown = Song(@"d", nil, 0);
    YTAssert(PLFadeBetween(a, 200, b, NO, 4) == 4);
    YTAssert(PLFadeBetween(a, 200, b, NO, 0) == 0);
    YTAssert(PLFadeBetween(a, 200, brief, NO, 4) == 2);
    YTAssert(PLFadeBetween(brief, 6, a, NO, 4) == 2);
    YTAssert(PLFadeBetween(a, 200, unknown, NO, 4) == 4);
    YTAssert(PLFadeBetween(a, 0, b, NO, 4) == 0);
    YTAssert(PLFadeBetween(a, 200, nil, NO, 4) == 0);
    YTAssert(PLFadeBetween(a, 1, b, NO, 4) == 0);
}

static void AlbumsStayWhole(void) {
    PLSong *a = Song(@"a", @"One", 200), *b = Song(@"b", @"One", 180);
    YTAssert(PLFadeBetween(a, 200, b, NO, 4) == 0);
    YTAssert(PLFadeBetween(a, 200, b, YES, 4) == 4);
    a.album = b.album = @"";
    YTAssert(PLFadeBetween(a, 200, b, NO, 4) == 4);
}

static void GainsKeepTheLoudness(void) {
    YTAssert(PLFadeGain(0, 4) == 0 && PLFadeGain(-1, 4) == 0);
    YTAssert(fabs(PLFadeGain(4, 4) - 1) < 1e-9 && fabs(PLFadeGain(9, 4) - 1) < 1e-9);
    YTAssert(PLFadeGain(0, 0) == 1);
    for (double t = 0; t <= 4; t += 0.5) YTAssert(fabs(pow(PLFadeGain(t, 4), 2) + pow(PLFadeGain(4 - t, 4), 2) - 1) < 1e-9);
}

static void CoversStandInARow(void) {
    PLCoverPlace middle = PLPlaceOfCover(0), left = PLPlaceOfCover(-1), right = PLPlaceOfCover(1), far = PLPlaceOfCover(3);
    YTAssert(middle.x == 0 && middle.angle == 0 && middle.depth == 0);
    YTAssert(left.x == -right.x && left.angle == -right.angle && left.depth == right.depth);
    // Those at the left face right.
    YTAssert(left.angle > 1 && left.depth < 0);
    YTAssert(far.angle == right.angle && far.depth == right.depth && far.x > right.x + 0.4);
    double before = -100;
    for (double d = -4; d <= 4; d += 0.25) {
        YTAssert(PLPlaceOfCover(d).x > before);
        before = PLPlaceOfCover(d).x;
    }
}

void YTRunFadeTests(void) {
    FadesFitTheSongs();
    AlbumsStayWhole();
    GainsKeepTheLoudness();
    CoversStandInARow();
}
