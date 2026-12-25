#import <AVFoundation/AVFoundation.h>

/// Decibels for each band. Songs that are playing change at once.
void PLTapSetGains(NSArray<NSNumber *> *gains);

/// Sends the sound of a song through the equalizer. Works for files only: iOS does not hand out the sound of a stream.
AVAudioMix *PLEqualizedMix(AVAssetTrack *track);

#if PL_DEMO
/// How many samples went through the equalizer.
long PLTapSampleCount(void);
#endif
