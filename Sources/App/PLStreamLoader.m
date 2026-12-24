#import "PLStreamLoader.h"

#import "PLReport.h"
#import "YTInnerTube.h"
#import "YTPlayerInfo.h"

void PLSend(NSURLRequest *request, void (^completion)(NSData *data, NSError *error)) {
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

/// One visitor ID serves until the app is closed.
static void LoadVisitor(void (^completion)(NSString *visitorData, NSError *error)) {
    static NSString *kept;
    if (kept) return completion(kept, nil);
    PLSend(YTVisitorRequest(), ^(NSData *data, NSError *error) {
        if (data) kept = YTVisitorDataFromReply(data, &error);
        completion(kept, error);
    });
}

void PLLoadStream(NSString *videoID, void (^completion)(NSURL *sound, NSURL *master, NSError *error)) {
    LoadVisitor(^(NSString *visitorData, NSError *error) {
        if (!visitorData) return completion(nil, nil, error);
        PLSend(YTPlayerRequest(videoID, visitorData), ^(NSData *reply, NSError *error) {
            YTPlayerInfo *info = reply ? YTPlayerInfoFromReply(reply, &error) : nil;
            if (!info) return completion(nil, nil, error);
            NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:info.playlistURL];
            [request setValue:YTPlayerUserAgent() forHTTPHeaderField:@"User-Agent"];
            PLSend(request, ^(NSData *data, NSError *error) {
                if (!data) return completion(nil, nil, error);
                NSString *master = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
                NSURL *sound = YTSoundPlaylistURL(master, info.playlistURL, info.audioTrackID);
                if (!sound) PLLog(@"The playlist has no sound of its own (%lu bytes)", (unsigned long)data.length);
                completion(sound, info.playlistURL, nil);
            });
        });
    });
}
