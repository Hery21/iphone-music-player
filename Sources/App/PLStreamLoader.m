#import "PLStreamLoader.h"

#import "PLReport.h"
#import "YTInnerTube.h"
#import "YTPlayerInfo.h"

/// How long a stream is kept, in seconds. YouTube's last about six hours, and a song must also play to its end.
static const NSTimeInterval StreamLife = 4 * 3600;

@interface PLStream ()
@property (nonatomic, strong) NSDate *loaded;
@end

@implementation PLStream
@end

void PLSend(NSURLRequest *request, void (^completion)(NSData *data, NSError *error)) {
#if PL_DEMO
    // YouTube refuses the machine that runs the simulator. A server there stands for it: see tools/simulator.sh.
    if ([request.URL.host hasPrefix:@"youtubei"]) {
        NSString *body = [[NSString alloc] initWithData:request.HTTPBody ?: [NSData data] encoding:NSUTF8StringEncoding];
        NSString *page = [body containsString:@"\"continuation\""] ? @"page2" : @"page1";
        request = [NSURLRequest requestWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"http://localhost:8765/%@.json", page]]];
    }
#endif
    void (^handler)(NSData *, NSURLResponse *, NSError *) = ^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        if (!error && status != 200) {
            NSString *description = [NSString stringWithFormat:@"%@ answered HTTP %ld", request.URL.host, (long)status];
            error = [NSError errorWithDomain:YTInnerTubeErrorDomain
                                        code:status
                                    userInfo:@{ NSLocalizedDescriptionKey : description }];
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(error ? nil : data, error); });
    };
    [[[NSURLSession sharedSession] dataTaskWithRequest:request completionHandler:handler] resume];
}

void PLSendForStream(NSURL *url, void (^completion)(NSData *data, NSError *error)) {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    [request setValue:YTPlayerUserAgent() forHTTPHeaderField:@"User-Agent"];
    PLSend(request, completion);
}

/// One visitor ID serves until the app is closed.
static void LoadVisitor(void (^completion)(NSString *visitorData, NSError *error)) {
    static NSString *kept;
    if (kept) return completion(kept, nil);
    PLSend(YTVisitorRequest(), ^(NSData *data, NSError *error) {
        if (data) kept = YTVisitorDataFromReply(data, &error);
        completion(kept, error);
    });
}

static NSMutableDictionary<NSString *, PLStream *> *Streams(void) {
    static NSMutableDictionary *streams;
    if (!streams) streams = [NSMutableDictionary dictionary];
    return streams;
}

/// YouTube's refusals, for a minute: the same question right after a "no" would only be a second try.
static NSMutableDictionary<NSString *, NSDictionary *> *Refusals(void) {
    static NSMutableDictionary *refusals;
    if (!refusals) refusals = [NSMutableDictionary dictionary];
    return refusals;
}

/// YouTube took the app for a robot. For this long, in seconds, no song is asked for.
static const NSTimeInterval BotCheckPause = 600;
static NSDate *botCheckDate;
static NSError *botCheckError;

BOOL PLYouTubeIsRefusing(void) {
    return botCheckDate && -botCheckDate.timeIntervalSinceNow < BotCheckPause;
}

void PLForgetStream(NSString *videoID) {
    if (videoID) [Streams() removeObjectForKey:videoID];
}

void PLLoadStream(NSString *videoID, void (^completion)(PLStream *stream, NSError *error)) {
#if PL_DEMO
    // A stream from the Mac that runs the simulator: see tools/simulator.sh.
    if ([videoID isEqualToString:@"local"]) {
        PLStream *local = [[PLStream alloc] init];
        local.sound = local.master = [NSURL URLWithString:@"http://localhost:8765/sound.m3u8"];
        local.bitsPerSecond = 129478; // As YouTube says of its songs.
        return completion(local, nil);
    }
#endif
    PLStream *known = Streams()[videoID];
    if (known && -known.loaded.timeIntervalSinceNow < StreamLife) return completion(known, nil);
    if (PLYouTubeIsRefusing()) return completion(nil, botCheckError);
    NSDictionary *refusal = Refusals()[videoID];
    if (refusal && -[refusal[@"date"] timeIntervalSinceNow] < 60) return completion(nil, refusal[@"error"]);

    LoadVisitor(^(NSString *visitorData, NSError *error) {
        if (!visitorData) return completion(nil, error);
        PLSend(YTPlayerRequest(videoID, visitorData), ^(NSData *reply, NSError *error) {
            YTPlayerInfo *info = reply ? YTPlayerInfoFromReply(reply, &error) : nil;
            if (!info) {
                if (YTIsBotCheck(error)) {
                    botCheckDate = [NSDate date];
                    botCheckError = error;
                }
                if ([error.domain isEqualToString:YTInnerTubeErrorDomain]) Refusals()[videoID] = @{ @"date" : [NSDate date], @"error" : error };
                return completion(nil, error);
            }
            PLSendForStream(info.playlistURL, ^(NSData *data, NSError *error) {
                if (!data) return completion(nil, error);
                NSString *master = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
                PLStream *stream = [[PLStream alloc] init];
                stream.master = info.playlistURL;
                stream.sound = YTSoundPlaylistURL(master, info.playlistURL, info.audioTrackID);
                stream.loudness = info.loudness;
                stream.bitsPerSecond = info.bitsPerSecond;
                stream.loaded = [NSDate date];
                if (!stream.sound) PLLog(@"The playlist has no sound of its own (%lu bytes)", (unsigned long)data.length);
                Streams()[videoID] = stream;
                completion(stream, nil);
            });
        });
    });
}
