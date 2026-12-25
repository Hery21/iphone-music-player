#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, PLLookKind) { PLLookTape, PLLookWheel, PLLookClassic };

/// Sent when the look or its colours changed.
extern NSNotificationName const PLLookDidChange;

/// What the user chose in the settings. Kept by iOS.
@interface PLSettings : NSObject
@property (class, nonatomic) PLLookKind look;
@property (class, nonatomic) BOOL isLight;
/// The last searches, newest first.
@property (class, nonatomic, readonly) NSArray<NSString *> *searches;
+ (void)addSearch:(NSString *)search;
+ (void)clearSearches;
@end
