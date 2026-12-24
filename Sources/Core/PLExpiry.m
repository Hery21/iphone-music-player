#import "PLExpiry.h"

NSDate *PLExpiryFromProfile(NSData *profile) {
    if (!profile) return nil;
    NSData *start = [@"<?xml" dataUsingEncoding:NSUTF8StringEncoding];
    NSData *end = [@"</plist>" dataUsingEncoding:NSUTF8StringEncoding];
    NSRange first = [profile rangeOfData:start options:0 range:NSMakeRange(0, [profile length])];
    if (first.location == NSNotFound) return nil;
    NSRange rest = NSMakeRange(first.location, [profile length] - first.location);
    NSRange last = [profile rangeOfData:end options:0 range:rest];
    if (last.location == NSNotFound) return nil;
    NSData *xml = [profile subdataWithRange:NSMakeRange(first.location, NSMaxRange(last) - first.location)];
    id plist = [NSPropertyListSerialization propertyListWithData:xml options:0 format:NULL error:NULL];
    id date = [plist isKindOfClass:[NSDictionary class]] ? [plist objectForKey:@"ExpirationDate"] : nil;
    return [date isKindOfClass:[NSDate class]] ? date : nil;
}
