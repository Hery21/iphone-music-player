#import "PLSettings.h"

NSNotificationName const PLLookDidChange = @"PLLookDidChange";

static NSString *const LookKey = @"look", *const LightKey = @"light", *const SearchesKey = @"searches";

static NSUserDefaults *Defaults(void) {
    return [NSUserDefaults standardUserDefaults];
}

@implementation PLSettings

+ (PLLookKind)look {
    NSInteger look = [Defaults() integerForKey:LookKey];
    return look >= PLLookTape && look <= PLLookClassic ? look : PLLookTape;
}

+ (void)setLook:(PLLookKind)look {
    [Defaults() setInteger:look forKey:LookKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:PLLookDidChange object:nil];
}

+ (BOOL)isLight {
    return [Defaults() boolForKey:LightKey];
}

+ (void)setIsLight:(BOOL)isLight {
    [Defaults() setBool:isLight forKey:LightKey];
    [[NSNotificationCenter defaultCenter] postNotificationName:PLLookDidChange object:nil];
}

+ (NSArray<NSString *> *)searches {
    return [Defaults() stringArrayForKey:SearchesKey] ?: @[];
}

+ (void)addSearch:(NSString *)search {
    NSMutableArray *searches = [self.searches mutableCopy];
    [searches removeObject:search];
    [searches insertObject:search atIndex:0];
    while (searches.count > 8) [searches removeLastObject];
    [Defaults() setObject:searches forKey:SearchesKey];
}

+ (void)clearSearches {
    [Defaults() removeObjectForKey:SearchesKey];
}

@end
