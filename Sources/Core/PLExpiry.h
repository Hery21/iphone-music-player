#import <Foundation/Foundation.h>

/// When an app installed with an Apple ID stops opening, from its embedded.mobileprovision. Nil if the file does not say.
/// The file is a signed message with a property list inside.
NSDate *PLExpiryFromProfile(NSData *profile);
