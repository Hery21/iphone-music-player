#import "PLFade.h"

#include <math.h>

#import "PLSong.h"

/// Shorter than this it would only sound like a mistake.
static const double ShortestFade = 0.5;

double PLFadeBetween(PLSong *song, double duration, PLSong *next, BOOL shuffled, double wanted) {
    if (!song || !next || duration <= 0) return 0;
    if (!shuffled && [song.album length] && [song.album isEqualToString:next.album]) return 0;
    double shorter = next.duration > 0 ? MIN(duration, next.duration) : duration;
    double fade = MIN(wanted, shorter / 3);
    return fade < ShortestFade ? 0 : fade;
}

double PLFadeGain(double seconds, double fade) {
    if (fade <= 0) return 1;
    return sin(MIN(MAX(seconds / fade, 0), 1) * M_PI / 2);
}
