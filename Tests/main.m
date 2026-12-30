#import "YTTest.h"

int YTTestFailures = 0;

void YTRunEqualizerTests(void);
void YTRunExpiryTests(void);
void YTRunFadeTests(void);
void YTRunInnerTubeTests(void);
void YTRunLibraryTests(void);
void YTRunLyricsTests(void);
void YTRunMusicPageTests(void);
void YTRunPlayerInfoTests(void);
void YTRunQualityTests(void);
void YTRunQueueTests(void);
void YTRunSavedAudioTests(void);
void YTRunSongTests(void);
void YTRunTextTests(void);

int main(void) {
    @autoreleasepool {
        YTRunEqualizerTests();
        YTRunExpiryTests();
        YTRunFadeTests();
        YTRunInnerTubeTests();
        YTRunLibraryTests();
        YTRunLyricsTests();
        YTRunMusicPageTests();
        YTRunPlayerInfoTests();
        YTRunQualityTests();
        YTRunQueueTests();
        YTRunSavedAudioTests();
        YTRunSongTests();
        YTRunTextTests();
    }
    fprintf(stderr, YTTestFailures ? "%d checks failed\n" : "All tests passed\n", YTTestFailures);
    return YTTestFailures != 0;
}
