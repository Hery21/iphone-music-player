#import "PLQuality.h"
#import "YTTest.h"

void YTRunQualityTests(void) {
    YTAssertEqual(PLQualityText('alac', 900000, 44100, 16), @"Lossless 16-bit/44.1 kHz");
    YTAssertEqual(PLQualityText('flac', 0, 96000, 24), @"Lossless 24-bit/96 kHz");
    YTAssertEqual(PLQualityText('flac', 0, 48000, 0), @"Lossless 48 kHz");
    YTAssertEqual(PLQualityText('lpcm', 0, 0, 0), @"Lossless");
    YTAssertEqual(PLQualityText('aac ', 255700, 44100, 0), @"AAC 256 kbps");
    YTAssertEqual(PLQualityText('aac ', 129478, 44100, 0), @"AAC 128 kbps");
    YTAssertEqual(PLQualityText('aac ', 0, 44100, 0), @"AAC");
    YTAssertEqual(PLQualityText('.mp3', 245300, 44100, 0), @"MP3 245 kbps");
    YTAssertEqual(PLQualityText('aach', 48787, 44100, 0), @"HE-AAC 49 kbps");
    YTAssertEqual(PLQualityText('what', 128000, 44100, 0), nil);
}
