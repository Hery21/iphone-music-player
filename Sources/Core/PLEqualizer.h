#import <Foundation/Foundation.h>

/// An equalizer with five bands. The functions for a filter bank are plain C without memory of their own, because they run
/// on the thread that feeds the loudspeaker and must never wait.

enum { PLEqualizerBands = 5, PLEqualizerMaxGain = 12 };

/// In hertz. The lowest and highest band also change everything below and above.
extern const double PLEqualizerFrequencies[PLEqualizerBands];
/// "60" or "14k".
NSString *PLEqualizerBandName(int band);

/// Names of ready-made settings, the first one being "Off".
NSArray *PLEqualizerPresets(void);
/// Decibels for each band, as NSNumber. Nil for an unknown name.
NSArray *PLEqualizerGainsOfPreset(NSString *name);
/// The name of the preset with these gains, or "Custom".
NSString *PLEqualizerPresetOfGains(NSArray *gains);

typedef struct {
    double factors[PLEqualizerBands][5];
    double memory[2][PLEqualizerBands][2];
    /// Makes everything quieter by as much as the loudest frequency is raised, so that nothing is distorted.
    double volume;
} PLFilterBank;

/// Sets the gains, in decibels. The sound goes on without a break.
void PLFilterBankSet(PLFilterBank *bank, const float *gains, double sampleRate);
/// Forgets the sound before, for a new song or after moving within it.
void PLFilterBankReset(PLFilterBank *bank);
/// Changes `count` samples in place, each `stride` after the one before. `channel` is 0 or 1.
void PLFilterBankProcess(PLFilterBank *bank, int channel, float *samples, long count, long stride);
/// How much a frequency is raised, in decibels, without `volume`.
double PLFilterBankGain(const PLFilterBank *bank, double frequency, double sampleRate);
