#import <Foundation/Foundation.h>

extern int YTTestFailures;

#define YTAssert(condition)                                                       \
    do {                                                                          \
        if (!(condition)) {                                                       \
            YTTestFailures++;                                                     \
            fprintf(stderr, "%s:%d: %s: failed: %s\n", __FILE__, __LINE__,        \
                    __func__, #condition);                                        \
        }                                                                         \
    } while (0)

#define YTAssertEqual(actual, expected)                                           \
    do {                                                                          \
        id a = (actual), e = (expected);                                          \
        if (a != e && ![a isEqual:e]) {                                           \
            YTTestFailures++;                                                     \
            fprintf(stderr, "%s:%d: %s: got <%s>, expected <%s>\n", __FILE__,     \
                    __LINE__, __func__, [[a description] UTF8String],             \
                    [[e description] UTF8String]);                                \
        }                                                                         \
    } while (0)
