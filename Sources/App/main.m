#import <UIKit/UIKit.h>

#import "PLPlayer.h"
#import "PLReport.h"
#import "PLRootViewController.h"
#import "PLStore.h"

#if PL_DEMO
void PLRunDemo(UIWindow *window);
#endif

@interface PLAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation PLAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
#if PL_DEMO
    PLRunDemo(self.window);
    return YES;
#endif
    [self countOpening];
    self.window.rootViewController = [[PLRootViewController alloc] init];
    [self.window makeKeyAndVisible];
    [[PLPlayer shared] restoreQueue];
    [[NSNotificationCenter defaultCenter] addObserverForName:@"PLOpenPhoneSettings" object:nil queue:nil usingBlock:^(NSNotification *notification) {
        [application openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil];
    }];
    return YES;
}

/// Shows later whether the app's files survived installing it again.
- (void)countOpening {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (![defaults objectForKey:@"firstOpened"]) [defaults setObject:[NSDate date] forKey:@"firstOpened"];
    [defaults setInteger:[defaults integerForKey:@"timesOpened"] + 1 forKey:@"timesOpened"];
    PLLog(@"--- version %@ on iOS %@, opened %ld times ---", [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"],
          [UIDevice currentDevice].systemVersion, (long)[defaults integerForKey:@"timesOpened"]);
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
#if !PL_DEMO
    // Songs may have been added in the meantime.
    [[PLStore shared] read];
#endif
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    [[PLPlayer shared] keepQueue];
}

- (void)applicationWillTerminate:(UIApplication *)application {
    [[PLPlayer shared] keepQueue];
}

- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url options:(NSDictionary *)options {
    if (!url.isFileURL) return NO;
    [[PLStore shared] importFile:url];
    return YES;
}

@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([PLAppDelegate class]));
    }
}
