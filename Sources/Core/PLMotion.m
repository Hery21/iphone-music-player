#import "PLMotion.h"

#include <math.h>

double PLReelRadius(double amount, double emptyRadius, double fullRadius) {
    amount = MIN(MAX(amount, 0), 1);
    return sqrt(emptyRadius * emptyRadius + amount * (fullRadius * fullRadius - emptyRadius * emptyRadius));
}

double PLAngleBetween(double from, double to) {
    return remainder(to - from, 2 * M_PI);
}

PLCoverPlace PLPlaceOfCover(double distance) {
    static const double firstGap = 0.86, nextGap = 0.27, sideDepth = -0.45, sideAngle = 1.13;
    double turned = MIN(MAX(distance, -1), 1);
    PLCoverPlace place = { turned * firstGap + (distance - turned) * nextGap, fabs(turned) * sideDepth, -turned * sideAngle };
    return place;
}

/// A step for each 20 degrees: 18 songs for a slow full turn.
static const double AngleOfStep = M_PI / 9;

@implementation PLWheelMotion

- (void)reset {
    _rest = 0;
    _speed = 0;
}

- (NSInteger)stepsForAngle:(double)angle seconds:(double)seconds {
    // Turned the other way: begin afresh, or the first movement back would have no effect.
    if (_rest * angle < 0) [self reset];
    double turnsPerSecond = fabs(angle) / (2 * M_PI) / MAX(seconds, 0.001);
    _speed = _speed * 0.7 + turnsPerSecond * 0.3;
    // One to one up to a turn each second, then up to 12 times as far.
    double factor = MIN(MAX(1, 1 + (_speed - 1) * 5), 12);
    _rest += angle * factor;
    NSInteger steps = (NSInteger)trunc(_rest / AngleOfStep);
    _rest -= steps * AngleOfStep;
    return steps;
}

@end
