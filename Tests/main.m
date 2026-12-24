#import "YTTest.h"

int YTTestFailures = 0;

void YTRunExpiryTests(void);
void YTRunInnerTubeTests(void);
void YTRunLyricsTests(void);
void YTRunPlayerInfoTests(void);
void YTRunQueueTests(void);
void YTRunSongTests(void);

int main(void) {
    @autoreleasepool {
        YTRunExpiryTests();
        YTRunInnerTubeTests();
        YTRunLyricsTests();
        YTRunPlayerInfoTests();
        YTRunQueueTests();
        YTRunSongTests();
    }
    fprintf(stderr, YTTestFailures ? "%d checks failed\n" : "All tests passed\n", YTTestFailures);
    return YTTestFailures != 0;
}
