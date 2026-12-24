#import <Foundation/Foundation.h>

/// The app's log: over USB with the prefix "MT ", and in Documents/report.txt for the user to send.
/// Never write stream URLs into it: they hold the user's IP address.
void PLLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);

NSURL *PLReportURL(void);

/// An error without its user info, which can hold stream URLs.
NSString *PLDescribe(NSError *error);
