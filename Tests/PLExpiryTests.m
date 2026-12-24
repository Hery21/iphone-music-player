#import "PLExpiry.h"
#import "YTTest.h"

static NSData *Profile(NSString *plist) {
    NSMutableData *data = [NSMutableData dataWithBytes:"\x30\x82\x00\xff" length:4];
    [data appendData:[plist dataUsingEncoding:NSUTF8StringEncoding]];
    [data appendBytes:"\xa0\x00\x82" length:3];
    return data;
}

void YTRunExpiryTests(void) {
    NSString *format = @"<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict>%@</dict></plist>";
    NSString *date = @"<key>ExpirationDate</key><date>2027-01-02T03:04:05Z</date>";
    NSDate *expiry = PLExpiryFromProfile(Profile([NSString stringWithFormat:format, date]));
    YTAssert([expiry timeIntervalSince1970] == 1798859045);
    YTAssertEqual(PLExpiryFromProfile(Profile([NSString stringWithFormat:format, @""])), nil);
    YTAssertEqual(PLExpiryFromProfile(Profile(@"<?xml no end")), nil);
    YTAssertEqual(PLExpiryFromProfile([NSData data]), nil);
    YTAssertEqual(PLExpiryFromProfile(nil), nil);
}
