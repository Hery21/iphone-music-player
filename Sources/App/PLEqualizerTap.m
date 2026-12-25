#import "PLEqualizerTap.h"

#import <MediaToolbox/MediaToolbox.h>
#include <stdatomic.h>

#import "PLEqualizer.h"

// The functions below run on the thread that feeds the loudspeaker. They must not wait, so the gains come to them as
// atomic numbers, with a count that says when they changed.
static _Atomic float sharedGains[PLEqualizerBands];
static atomic_uint gainsVersion = 1;
#if PL_DEMO
static atomic_long sampleCount;

long PLTapSampleCount(void) {
    return atomic_load(&sampleCount);
}
#endif

void PLTapSetGains(NSArray<NSNumber *> *gains) {
    for (NSUInteger i = 0; i < PLEqualizerBands && i < gains.count; i++) atomic_store(&sharedGains[i], gains[i].floatValue);
    atomic_fetch_add(&gainsVersion, 1);
}

typedef struct {
    PLFilterBank bank;
    unsigned version;
    double sampleRate;
    BOOL isUsable;
} Tap;

static void TapInit(MTAudioProcessingTapRef tap, void *info, void **storage) {
    *storage = calloc(1, sizeof(Tap));
}

static void TapFinalize(MTAudioProcessingTapRef tap) {
    free(MTAudioProcessingTapGetStorage(tap));
}

static void TapPrepare(MTAudioProcessingTapRef tap, CMItemCount maxFrames, const AudioStreamBasicDescription *format) {
    Tap *state = MTAudioProcessingTapGetStorage(tap);
    state->sampleRate = format->mSampleRate;
    state->isUsable = format->mFormatID == kAudioFormatLinearPCM && (format->mFormatFlags & kAudioFormatFlagIsFloat) && format->mBitsPerChannel == 32;
    state->version = 0;
    PLFilterBankReset(&state->bank);
}

static void TapUnprepare(MTAudioProcessingTapRef tap) {
}

static void TapProcess(MTAudioProcessingTapRef tap, CMItemCount frames, MTAudioProcessingTapFlags flags, AudioBufferList *buffers,
                       CMItemCount *framesOut, MTAudioProcessingTapFlags *flagsOut) {
    if (MTAudioProcessingTapGetSourceAudio(tap, frames, buffers, flagsOut, NULL, framesOut) != noErr) return;
    Tap *state = MTAudioProcessingTapGetStorage(tap);
    if (!state->isUsable) return;
    if (*flagsOut & kMTAudioProcessingTapFlag_StartOfStream) PLFilterBankReset(&state->bank);
    unsigned version = atomic_load(&gainsVersion);
    if (version != state->version) {
        float gains[PLEqualizerBands];
        for (int i = 0; i < PLEqualizerBands; i++) gains[i] = atomic_load(&sharedGains[i]);
        PLFilterBankSet(&state->bank, gains, state->sampleRate);
        state->version = version;
    }
    // Either a buffer for each channel, or one with the channels taking turns.
    int channel = 0;
    for (UInt32 i = 0; i < buffers->mNumberBuffers; i++) {
        AudioBuffer *buffer = &buffers->mBuffers[i];
        for (UInt32 j = 0; j < buffer->mNumberChannels && channel < 2; j++, channel++) {
            PLFilterBankProcess(&state->bank, channel, (float *)buffer->mData + j, (long)*framesOut, buffer->mNumberChannels);
        }
    }
#if PL_DEMO
    atomic_fetch_add(&sampleCount, (long)*framesOut);
#endif
}

AVAudioMix *PLEqualizedMix(AVAssetTrack *track) {
    if (!track) return nil;
    MTAudioProcessingTapCallbacks callbacks = {
        .version = kMTAudioProcessingTapCallbacksVersion_0,
        .init = TapInit,
        .finalize = TapFinalize,
        .prepare = TapPrepare,
        .unprepare = TapUnprepare,
        .process = TapProcess,
    };
    MTAudioProcessingTapRef tap = NULL;
    if (MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap) != noErr || !tap) return nil;
    AVMutableAudioMixInputParameters *parameters = [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:track];
    parameters.audioTapProcessor = tap;
    CFRelease(tap);
    AVMutableAudioMix *mix = [AVMutableAudioMix audioMix];
    mix.inputParameters = @[ parameters ];
    return mix;
}
