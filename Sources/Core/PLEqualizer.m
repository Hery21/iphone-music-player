#import "PLEqualizer.h"

#include <math.h>

const double PLEqualizerFrequencies[PLEqualizerBands] = { 60, 230, 910, 3600, 14000 };

NSString *PLEqualizerBandName(int band) {
    double frequency = PLEqualizerFrequencies[band];
    return frequency < 1000 ? [NSString stringWithFormat:@"%g", frequency] : [NSString stringWithFormat:@"%gk", frequency / 1000];
}

typedef struct {
    const char *name;
    int gains[PLEqualizerBands];
} Preset;

static const Preset Presets[] = {
    { "Off", { 0, 0, 0, 0, 0 } },      { "More bass", { 7, 4, 0, 0, 0 } },  { "Less bass", { -7, -4, 0, 0, 0 } },
    { "More treble", { 0, 0, 0, 4, 7 } }, { "Voices", { -4, 0, 4, 4, 0 } },   { "Rock", { 5, 2, -2, 2, 5 } },
    { "Electronic", { 6, 3, -2, 1, 4 } }, { "Quiet listening", { 6, 2, 0, 2, 5 } }, { "Small speaker", { -6, 3, 4, 3, 1 } },
};
static const int PresetCount = sizeof(Presets) / sizeof(Presets[0]);

static NSArray *GainsOf(const Preset *preset) {
    NSMutableArray *gains = [NSMutableArray array];
    for (int i = 0; i < PLEqualizerBands; i++) [gains addObject:[NSNumber numberWithFloat:preset->gains[i]]];
    return gains;
}

NSArray *PLEqualizerPresets(void) {
    NSMutableArray *names = [NSMutableArray array];
    for (int i = 0; i < PresetCount; i++) [names addObject:[NSString stringWithUTF8String:Presets[i].name]];
    return names;
}

NSArray *PLEqualizerGainsOfPreset(NSString *name) {
    for (int i = 0; i < PresetCount; i++) {
        if ([name isEqualToString:[NSString stringWithUTF8String:Presets[i].name]]) return GainsOf(&Presets[i]);
    }
    return nil;
}

NSString *PLEqualizerPresetOfGains(NSArray *gains) {
    for (int i = 0; i < PresetCount; i++) {
        if ([gains isEqual:GainsOf(&Presets[i])]) return [NSString stringWithUTF8String:Presets[i].name];
    }
    return @"Custom";
}

// The usual formulas for such filters, from Robert Bristow-Johnson's "Audio EQ Cookbook".

static void SetBand(double *factors, int band, double gain, double sampleRate) {
    double frequency = PLEqualizerFrequencies[band];
    if (gain == 0 || frequency > sampleRate * 0.45) {
        factors[0] = 1;
        factors[1] = factors[2] = factors[3] = factors[4] = 0;
        return;
    }
    double a = pow(10, gain / 40), angle = 2 * M_PI * frequency / sampleRate, c = cos(angle), s = sin(angle);
    double b0, b1, b2, a0, a1, a2;
    if (band == 0 || band == PLEqualizerBands - 1) {
        // Everything below the lowest, or above the highest band.
        double side = band == 0 ? 1 : -1, slope = 2 * sqrt(a) * s / 2 * sqrt(2);
        b0 = a * ((a + 1) - side * (a - 1) * c + slope);
        b1 = side * 2 * a * ((a - 1) - side * (a + 1) * c);
        b2 = a * ((a + 1) - side * (a - 1) * c - slope);
        a0 = (a + 1) + side * (a - 1) * c + slope;
        a1 = side * -2 * ((a - 1) + side * (a + 1) * c);
        a2 = (a + 1) + side * (a - 1) * c - slope;
    } else {
        double width = s / (2 * 0.8); // Each band reaches about to its neighbours.
        b0 = 1 + width * a;
        b1 = a1 = -2 * c;
        b2 = 1 - width * a;
        a0 = 1 + width / a;
        a2 = 1 - width / a;
    }
    factors[0] = b0 / a0;
    factors[1] = b1 / a0;
    factors[2] = b2 / a0;
    factors[3] = a1 / a0;
    factors[4] = a2 / a0;
}

double PLFilterBankGain(const PLFilterBank *bank, double frequency, double sampleRate) {
    double angle = 2 * M_PI * frequency / sampleRate, c1 = cos(angle), s1 = sin(angle), c2 = cos(2 * angle), s2 = sin(2 * angle), total = 0;
    for (int band = 0; band < PLEqualizerBands; band++) {
        const double *f = bank->factors[band];
        double upReal = f[0] + f[1] * c1 + f[2] * c2, upImaginary = f[1] * s1 + f[2] * s2;
        double downReal = 1 + f[3] * c1 + f[4] * c2, downImaginary = f[3] * s1 + f[4] * s2;
        total += 10 * log10((upReal * upReal + upImaginary * upImaginary) / (downReal * downReal + downImaginary * downImaginary));
    }
    return total;
}

void PLFilterBankSet(PLFilterBank *bank, const float *gains, double sampleRate) {
    for (int band = 0; band < PLEqualizerBands; band++) SetBand(bank->factors[band], band, gains[band], sampleRate);
    double highest = 0;
    for (double frequency = 20; frequency < sampleRate * 0.45; frequency *= 1.2) {
        highest = MAX(highest, PLFilterBankGain(bank, frequency, sampleRate));
    }
    bank->volume = pow(10, -highest / 20);
}

void PLFilterBankReset(PLFilterBank *bank) {
    memset(bank->memory, 0, sizeof(bank->memory));
}

void PLFilterBankProcess(PLFilterBank *bank, int channel, float *samples, long count, long stride) {
    double volume = bank->volume;
    for (long i = 0; i < count; i++) samples[i * stride] *= volume;
    for (int band = 0; band < PLEqualizerBands; band++) {
        const double *f = bank->factors[band];
        if (f[0] == 1 && f[1] == 0 && f[3] == 0) continue; // This band changes nothing.
        double first = bank->memory[channel][band][0], second = bank->memory[channel][band][1];
        for (long i = 0; i < count; i++) {
            double in = samples[i * stride], out = f[0] * in + first;
            first = f[1] * in - f[3] * out + second;
            second = f[2] * in - f[4] * out;
            samples[i * stride] = (float)out;
        }
        // Numbers next to nothing, after the sound has ended, would be very slow to compute with.
        bank->memory[channel][band][0] = fabs(first) < 1e-15 ? 0 : first;
        bank->memory[channel][band][1] = fabs(second) < 1e-15 ? 0 : second;
    }
}
