#import <UIKit/UIKit.h>

#import "PLLook.h"
#import "PLPages.h"

/// Keeps where the user is, and shows it in the look they chose. Changing the look replaces only the view.
@interface PLRootViewController : UIViewController <PLHost, PLNavigator>
#if PL_DEMO
- (void)showLyrics:(NSArray *)lyrics;
#endif
@end
