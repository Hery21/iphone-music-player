#import <Foundation/Foundation.h>

@class PLSong;

/// How long the end of a song and the beginning of the next sound together, in seconds, if the user wants `wanted`.
/// Short songs get less. 0 for songs of one album in its order, which may belong together.
double PLFadeBetween(PLSong *song, double duration, PLSong *next, BOOL shuffled, double wanted);

/// The volume, from 0 to 1, of a song that is `seconds` away from silence. Two songs together stay about equally loud.
double PLFadeGain(double seconds, double fade);
