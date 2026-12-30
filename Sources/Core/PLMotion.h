#import <Foundation/Foundation.h>

/// How the cassette, the wheel and the row of covers move.

/// The radius of the tape on a reel. `amount` is the part of the tape that is on it, from 0 to 1. The tape's side
/// stays the same size in all, so a nearly empty reel grows faster than a full one.
double PLReelRadius(double amount, double emptyRadius, double fullRadius);

/// The change from one angle to another, the short way round. In radians, from -pi to pi.
double PLAngleBetween(double from, double to);

/// Where a cover stands in a row of them, seen from the front: to the side and in depth, in widths of a cover, and turned
/// about its upright axis, in radians.
typedef struct {
    double x;
    double depth;
    double angle;
} PLCoverPlace;

/// `distance` is how many covers it is from the middle, negative at the left. The one in the middle faces the user, the
/// others face the middle.
PLCoverPlace PLPlaceOfCover(double distance);

/// Turns the movement of a finger on the wheel into steps in a list.
@interface PLWheelMotion : NSObject {
  @private
    double _rest;
    double _speed;
}
/// Forget the last movement: a finger was put down.
- (void)reset;
/// The steps for a turn by `angle` radians within `seconds`. Turning fast makes them larger, for long lists.
- (NSInteger)stepsForAngle:(double)angle seconds:(double)seconds;
@end
