#import "PLMotion.h"
#import "PLText.h"
#import "YTTest.h"

#include <math.h>

static void WritesTexts(void) {
    YTAssertEqual(PLTimeText(5), @"0:05");
    YTAssertEqual(PLTimeText(225.9), @"3:45");
    YTAssertEqual(PLTimeText(3723), @"1:02:03");
    YTAssertEqual(PLTimeText(-1), @"0:00");
    YTAssert(PLSecondsFromText(@"3:45") == 225);
    YTAssert(PLSecondsFromText(@"1:02:03") == 3723);
    YTAssert(PLSecondsFromText(@"1997") == 0);
    YTAssert(PLSecondsFromText(@"2.4B plays") == 0);
    YTAssert(PLSecondsFromText(nil) == 0);
    YTAssertEqual(PLCountText(1, @"song"), @"1 song");
    YTAssertEqual(PLCountText(0, @"song"), @"0 songs");
    YTAssert(PLNumberOfName(@"ab") == 97 * 31 + 98);
    YTAssert(PLNumberOfName(nil) == 0);
    YTAssertEqual(PLSizeText(340400000), @"340 MB");
    YTAssertEqual(PLSizeText(1240000000), @"1.2 GB");
}

static void WindsTheTape(void) {
    YTAssert(PLReelRadius(0, 10, 30) == 10);
    YTAssert(PLReelRadius(1, 10, 30) == 30);
    YTAssert(PLReelRadius(2, 10, 30) == 30);
    // The areas of both reels together stay the same.
    double left = PLReelRadius(0.3, 10, 30), right = PLReelRadius(0.7, 10, 30);
    YTAssert(fabs(left * left + right * right - 1000) < 0.001);
}

static void MeasuresAngles(void) {
    YTAssert(fabs(PLAngleBetween(3, -3) - (2 * M_PI - 6)) < 0.001);
    YTAssert(fabs(PLAngleBetween(1, 0.5) + 0.5) < 0.001);
}

static NSInteger Turn(double turns, double seconds) {
    PLWheelMotion *wheel = [[PLWheelMotion alloc] init];
    NSInteger steps = 0;
    for (int i = 0; i < 100; i++) steps += [wheel stepsForAngle:turns * 2 * M_PI / 100 seconds:seconds / 100];
    return steps;
}

static void TurnsTheWheel(void) {
    NSInteger slow = Turn(1, 3), back = Turn(-1, 3), fast = Turn(1, 0.3);
    YTAssert(slow >= 17 && slow <= 18);
    YTAssert(back == -slow);
    YTAssert(fast > 60 && fast < 220);
    PLWheelMotion *wheel = [[PLWheelMotion alloc] init];
    YTAssert([wheel stepsForAngle:0.3 seconds:1] == 0);
    YTAssert([wheel stepsForAngle:-0.36 seconds:1] == -1);
}

void YTRunTextTests(void) {
    WritesTexts();
    WindsTheTape();
    MeasuresAngles();
    TurnsTheWheel();
}
