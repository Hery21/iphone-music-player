#import "PLSong.h"

#import "YTJSON.h"

@implementation PLSong
@synthesize songID = _songID;
@synthesize title = _title;
@synthesize artist = _artist;
@synthesize album = _album;
@synthesize duration = _duration;
@synthesize loudness = _loudness;
@synthesize imageURL = _imageURL;
@synthesize artistID = _artistID;
@synthesize albumID = _albumID;

- (NSString *)placeOfKind:(NSString *)kind {
    return [self.songID hasPrefix:kind] ? [self.songID substringFromIndex:[kind length]] : nil;
}

- (NSString *)videoID {
    return [self placeOfKind:@"youtube:"];
}

- (NSString *)fileName {
    return [self placeOfKind:@"file:"];
}

static NSArray *TextKeys(void) {
    return @[ @"songID", @"title", @"artist", @"album", @"imageURL", @"artistID", @"albumID" ];
}

- (NSDictionary *)dictionary {
    NSMutableDictionary *dictionary = [NSMutableDictionary dictionary];
    for (NSString *key in TextKeys()) {
        NSString *value = [self valueForKey:key];
        if (value) [dictionary setObject:value forKey:key];
    }
    if (self.duration > 0) [dictionary setObject:[NSNumber numberWithDouble:self.duration] forKey:@"duration"];
    if (self.loudness != 0) [dictionary setObject:[NSNumber numberWithDouble:self.loudness] forKey:@"loudness"];
    return dictionary;
}

+ (PLSong *)songWithDictionary:(NSDictionary *)dictionary {
    PLSong *song = [[PLSong alloc] init];
    for (NSString *key in TextKeys()) [song setValue:YTValueAt(dictionary, key, [NSString class]) forKey:key];
    song.duration = [YTValueAt(dictionary, @"duration", [NSNumber class]) doubleValue];
    song.loudness = [YTValueAt(dictionary, @"loudness", [NSNumber class]) doubleValue];
    return song.songID && song.title ? song : nil;
}

- (BOOL)isEqual:(id)other {
    return [other isKindOfClass:[PLSong class]] && [self.songID isEqualToString:[(PLSong *)other songID]];
}

- (NSUInteger)hash {
    return [self.songID hash];
}

- (NSString *)description {
    return [NSString stringWithFormat:@"%@ (%@)", self.title, self.songID];
}

@end

PLSong *PLSongMake(NSString *kind, NSString *place, NSString *title, NSString *artist) {
    PLSong *song = [[PLSong alloc] init];
    song.songID = [NSString stringWithFormat:@"%@:%@", kind, place];
    song.title = title;
    song.artist = artist;
    return song;
}
