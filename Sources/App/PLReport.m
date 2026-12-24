#import "PLReport.h"

NSURL *PLReportURL(void) {
    NSURL *documents = [[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    return [documents URLByAppendingPathComponent:@"report.txt"];
}

void PLLog(NSString *format, ...) {
    va_list arguments;
    va_start(arguments, format);
    NSString *line = [[NSString alloc] initWithFormat:format arguments:arguments];
    va_end(arguments);
    NSLog(@"MT %@", line);

    static NSDateFormatter *formatter;
    if (!formatter) {
        formatter = [[NSDateFormatter alloc] init];
        formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        formatter.dateFormat = @"MM-dd HH:mm:ss";
    }
    NSString *entry = [NSString stringWithFormat:@"%@  %@\n", [formatter stringFromDate:[NSDate date]], line];
    NSData *data = [entry dataUsingEncoding:NSUTF8StringEncoding];
    NSFileHandle *file = [NSFileHandle fileHandleForWritingAtPath:PLReportURL().path];
    if (!file) {
        // Readable while the phone is locked: that is when the test writes.
        [data writeToURL:PLReportURL() options:NSDataWritingFileProtectionNone error:NULL];
        return;
    }
    [file seekToEndOfFile];
    [file writeData:data];
    [file closeFile];
}

NSString *PLDescribe(NSError *error) {
    if (!error) return @"no reason given";
    NSError *cause = error.userInfo[NSUnderlyingErrorKey];
    NSString *line = [NSString stringWithFormat:@"%@ (%@ %ld)", error.localizedDescription, error.domain, (long)error.code];
    return cause ? [line stringByAppendingFormat:@", caused by %@ %ld", cause.domain, (long)cause.code] : line;
}
