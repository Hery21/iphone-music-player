#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, PLLookKind) { PLLookTape, PLLookWheel, PLLookClassic };

/// Sent when the look or its colours changed.
extern NSNotificationName const PLLookDidChange;

/// What the user chose in the settings. Kept by iOS.
@interface PLSettings : NSObject
@property (class, nonatomic) PLLookKind look;
@property (class, nonatomic) BOOL isLight;
/// What a Mi Band shows and does. Off at first, because the lock screen and headphones follow it too.
@property (class, nonatomic) BOOL bandLyrics;
@property (class, nonatomic) BOOL bandLists;
/// The last searches, newest first.
@property (class, nonatomic, readonly) NSArray<NSString *> *searches;
+ (void)addSearch:(NSString *)search;
+ (void)clearSearches;
@end
