#import "PLEqualizer.h"
#import "YTTest.h"

#include <math.h>

static const double Rate = 44100;

static BOOL IsNear(double value, double wanted, double tolerance) {
    return fabs(value - wanted) <= tolerance;
}

/// How much a tone comes out louder, in decibels, measured on the sound itself.
static double MeasuredGain(PLFilterBank *bank, double frequency, long stride) {
    enum { Count = 44100 };
    static float samples[Count * 2];
    memset(samples, 0, sizeof(samples));
    for (long i = 0; i < Count; i++) samples[i * stride] = 0.25f * (float)sin(2 * M_PI * frequency * i / Rate);
    PLFilterBankReset(bank);
    // In parts, as a phone does it.
    for (long i = 0; i < Count; i += 1000) PLFilterBankProcess(bank, 1, samples + i * stride, MIN(1000, Count - i), stride);
    double sum = 0;
    for (long i = Count / 2; i < Count; i++) sum += samples[i * stride] * samples[i * stride];
    return 10 * log10(sum / (Count / 2) / (0.25 * 0.25 / 2));
}

static void RaisesTheRightTones(void) {
    PLFilterBank bank = { 0 };
    const float gains[] = { 6, 0, 0, 0, -6 };
    PLFilterBankSet(&bank, gains, Rate);
    YTAssert(IsNear(PLFilterBankGain(&bank, 25, Rate), 6, 0.6));
    YTAssert(IsNear(PLFilterBankGain(&bank, 60, Rate), 3, 0.3));
    YTAssert(IsNear(PLFilterBankGain(&bank, 1000, Rate), 0, 0.2));
    YTAssert(IsNear(PLFilterBankGain(&bank, 14000, Rate), -3, 0.3));
    YTAssert(IsNear(PLFilterBankGain(&bank, 20000, Rate), -6, 0.6));
    const float middle[] = { 0, 0, 9, 0, 0 };
    PLFilterBankSet(&bank, middle, Rate);
    YTAssert(IsNear(PLFilterBankGain(&bank, 910, Rate), 9, 0.01));
    YTAssert(fabs(PLFilterBankGain(&bank, 60, Rate)) < 0.3);
}

static void ChangesTheSoundAsComputed(void) {
    PLFilterBank bank = { 0 };
    const float gains[] = { 7, 4, -3, 2, 5 };
    PLFilterBankSet(&bank, gains, Rate);
    double tones[] = { 50, 230, 1000, 3000, 12000 };
    for (int i = 0; i < 5; i++) {
        double wanted = PLFilterBankGain(&bank, tones[i], Rate) + 20 * log10(bank.volume);
        YTAssert(IsNear(MeasuredGain(&bank, tones[i], 1 + i % 2), wanted, 0.1));
    }
}

static void NeverRaisesAboveTheOriginal(void) {
    const float all[] = { 12, 12, 12, 12, 12 };
    PLFilterBank bank = { 0 };
    PLFilterBankSet(&bank, all, Rate);
    for (double tone = 30; tone < 18000; tone *= 1.7) YTAssert(MeasuredGain(&bank, tone, 1) < 0.1);
}

static void LeavesTheSoundAloneWhenOff(void) {
    PLFilterBank bank = { 0 };
    const float off[] = { 0, 0, 0, 0, 0 };
    PLFilterBankSet(&bank, off, Rate);
    float samples[] = { 0.1f, -0.5f, 0.9f };
    PLFilterBankProcess(&bank, 0, samples, 3, 1);
    YTAssert(samples[0] == 0.1f && samples[1] == -0.5f && samples[2] == 0.9f);
}

static void WorksAtLowRates(void) {
    PLFilterBank bank = { 0 };
    const float gains[] = { 0, 0, 0, 0, 12 };
    PLFilterBankSet(&bank, gains, 22050); // Cannot hold 14 kHz.
    YTAssert(bank.volume == 1);
}

static void KnowsPresets(void) {
    YTAssertEqual([PLEqualizerPresets() objectAtIndex:0], @"Off");
    for (NSString *name in PLEqualizerPresets()) {
        NSArray *gains = PLEqualizerGainsOfPreset(name);
        YTAssert([gains count] == PLEqualizerBands);
        YTAssertEqual(PLEqualizerPresetOfGains(gains), name);
    }
    YTAssertEqual(PLEqualizerGainsOfPreset(@"?"), nil);
    YTAssertEqual(PLEqualizerPresetOfGains(@[ @1 ]), @"Custom");
    YTAssertEqual(PLEqualizerBandName(0), @"60");
    YTAssertEqual(PLEqualizerBandName(3), @"3.6k");
}

void YTRunEqualizerTests(void) {
    RaisesTheRightTones();
    ChangesTheSoundAsComputed();
    NeverRaisesAboveTheOriginal();
    LeavesTheSoundAloneWhenOff();
    WorksAtLowRates();
    KnowsPresets();
}
