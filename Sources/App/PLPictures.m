#import "PLPictures.h"

#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

#import "PLSong.h"
#import "PLStore.h"

#if PL_DEMO
UIImage *PLDemoCover;
#endif

static NSCache *Cache(void) {
    static NSCache *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cache = [[NSCache alloc] init];
        cache.totalCostLimit = 24 * 1000 * 1000; // Bytes. The phone has 1 GB for everything.
    });
    return cache;
}

static dispatch_queue_t Queue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("pictures", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0)); });
    return queue;
}

/// Draws the middle of a picture into a square, which also decodes it here and not while scrolling.
static UIImage *Square(UIImage *image, CGFloat points) {
    if (!image || image.size.width <= 0 || image.size.height <= 0) return nil;
    CGFloat factor = MAX(points / image.size.width, points / image.size.height);
    CGSize size = CGSizeMake(image.size.width * factor, image.size.height * factor);
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(points, points), YES, 0);
    [image drawInRect:CGRectMake((points - size.width) / 2, (points - size.height) / 2, size.width, size.height)];
    UIImage *square = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return square;
}

static void Finish(NSString *key, UIImage *image, CGFloat points, void (^completion)(UIImage *)) {
    UIImage *square = Square(image, points);
    dispatch_async(dispatch_get_main_queue(), ^{
        // Remember also that there is none.
        [Cache() setObject:square ?: [NSNull null] forKey:key cost:square ? (NSUInteger)(square.size.width * square.size.height * square.scale * square.scale * 4) : 100];
        completion(square);
    });
}

static BOOL GiveKnown(NSString *key, void (^completion)(UIImage *)) {
    id known = [Cache() objectForKey:key];
    if (known) completion([known isKindOfClass:[UIImage class]] ? known : nil);
    return known != nil;
}

/// Asked for a small picture, iOS may give none although there is a large one.
static UIImage *CoverOfItem(MPMediaItem *item, CGFloat points) {
    MPMediaItemArtwork *artwork = item.artwork;
    if (!artwork) return nil;
    for (NSNumber *size in @[ @(MAX(points, 100)), @300 ]) {
        UIImage *image = [artwork imageWithSize:CGSizeMake(size.doubleValue, size.doubleValue)];
        if (image) return image;
    }
    return artwork.bounds.size.width > 0 ? [artwork imageWithSize:artwork.bounds.size] : nil;
}

static UIImage *CoverInFile(NSURL *file) {
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:file options:nil];
    NSArray *items = [AVMetadataItem metadataItemsFromArray:asset.commonMetadata withKey:AVMetadataCommonKeyArtwork keySpace:AVMetadataKeySpaceCommon];
    NSData *data = [items.firstObject dataValue];
    return data ? [UIImage imageWithData:data] : nil;
}

void PLLoadPicture(NSString *url, CGFloat points, void (^completion)(UIImage *image)) {
    NSURL *address = url ? [NSURL URLWithString:url] : nil;
    if (!address) return completion(nil);
    NSString *key = [NSString stringWithFormat:@"%.0f %@", points, url];
    if (GiveKnown(key, completion)) return;
    NSURLRequest *request = [NSURLRequest requestWithURL:address cachePolicy:NSURLRequestReturnCacheDataElseLoad timeoutInterval:20];
    [[[NSURLSession sharedSession] dataTaskWithRequest:request
                                     completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
                                         // Offline now does not mean without a cover for ever.
                                         if (!data) return dispatch_async(dispatch_get_main_queue(), ^{ completion(nil); });
                                         dispatch_async(Queue(), ^{ Finish(key, [UIImage imageWithData:data], points, completion); });
                                     }] resume];
}

void PLLoadCover(PLSong *song, CGFloat points, void (^completion)(UIImage *image)) {
    if (!song) return completion(nil);
#if PL_DEMO
    if (PLDemoCover) return completion(PLDemoCover);
#endif
    PLStore *store = [PLStore shared];
    BOOL isSaved = song.videoID && [store isOnPhone:song];
    if (song.videoID && !isSaved) return PLLoadPicture(song.imageURL, points, completion);
    NSString *key = [NSString stringWithFormat:@"%.0f %@", points, song.songID];
    if (GiveKnown(key, completion)) return;
    MPMediaItem *item = [store musicItemOfSong:song];
    // Right after the start the Music app's songs are not known yet. That must not be remembered as "no cover".
    if (!item && !isSaved && !song.fileName) return completion(nil);
    NSURL *file = isSaved ? [store savedFileOfVideo:song.videoID extension:@"jpg"] : [store localURLOfSong:song];
    dispatch_async(Queue(), ^{
        UIImage *image = item     ? CoverOfItem(item, points)
                         : isSaved ? [UIImage imageWithContentsOfFile:file.path]
                         : file    ? CoverInFile(file)
                                   : nil;
        Finish(key, image, points, completion);
    });
}
