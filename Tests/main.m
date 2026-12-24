#import "YTTest.h"

int YTTestFailures = 0;

void YTRunExpiryTests(void);
void YTRunInnerTubeTests(void);
void YTRunPlayerInfoTests(void);
void YTRunSongTests(void);

int main(void) {
    @autoreleasepool {
        YTRunExpiryTests();
        YTRunInnerTubeTests();
        YTRunPlayerInfoTests();
        YTRunSongTests();
    }
    fprintf(stderr, YTTestFailures ? "%d checks failed\n" : "All tests passed\n", YTTestFailures);
    return YTTestFailures != 0;
}
