#import "PLQuality.h"

#include <math.h>

static NSString *NameOfCodec(uint32_t codec) {
    switch (codec) {
        case 'aac ': return @"AAC";
        case 'aach': case 'aacp': return @"HE-AAC";
        case '.mp3': return @"MP3";
        case 'opus': return @"Opus";
        case 'ac-3': return @"AC-3";
        default: return nil;
    }
}

/// Whole files are measured a little off, because of their headers: 255.7 is meant to be 256.
static long Kilobits(double bitsPerSecond) {
    static const int usual[] = { 96, 128, 160, 192, 224, 256, 320 };
    double kilobits = bitsPerSecond / 1000;
    for (int i = 0; i < 7; i++) {
        if (fabs(kilobits - usual[i]) <= usual[i] * 0.015) return usual[i];
    }
    return lround(kilobits);
}

NSString *PLQualityText(uint32_t codec, double bitsPerSecond, double sampleRate, int bitsPerSample) {
    if (codec == 'alac' || codec == 'flac' || codec == 'lpcm') {
        NSMutableString *text = [NSMutableString stringWithString:@"Lossless"];
        NSString *rate = sampleRate > 0 ? [NSString stringWithFormat:@"%g kHz", sampleRate / 1000] : nil;
        if (bitsPerSample > 0) [text appendFormat:@" %d-bit", bitsPerSample];
        if (rate) [text appendFormat:@"%@%@", bitsPerSample > 0 ? @"/" : @" ", rate];
        return text;
    }
    NSString *name = NameOfCodec(codec);
    if (!name || bitsPerSecond < 1000) return name;
    return [NSString stringWithFormat:@"%@ %ld kbps", name, Kilobits(bitsPerSecond)];
}
