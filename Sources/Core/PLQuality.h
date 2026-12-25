#import <Foundation/Foundation.h>

/// How a song is stored, in a few words: "Lossless 16-bit/44.1 kHz" or "AAC 256 kbps". `codec` is Core Audio's code of
/// four letters. The others are 0 if not known. Nil for a codec without a name here: better no label than a wrong one.
NSString *PLQualityText(uint32_t codec, double bitsPerSecond, double sampleRate, int bitsPerSample);
