#import "YTInnerTube.h"

#import "YTJSON.h"

NSString *const YTInnerTubeErrorDomain = @"YTInnerTubeErrorDomain";

static NSString *const UserAgent = @"Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 "
                                   @"(KHTML, like Gecko) Version/26.0 Safari/605.1.15";

// Keep both clients in step with yt-dlp (yt_dlp/extractor/youtube/_base.py).

static NSDictionary *PlayerClient(void) {
    return @{
        @"clientName" : @"VISIONOS",
        @"clientVersion" : @"1.02",
        @"deviceMake" : @"Apple",
        @"deviceModel" : @"RealityDevice17,1",
        @"osName" : @"visionOS",
        @"osVersion" : @"26.5.23O471",
        @"userAgent" : UserAgent,
        @"hl" : @"en",
        @"gl" : @"US",
    };
}

static NSDictionary *MusicClient(void) {
    return @{ @"clientName" : @"WEB_REMIX", @"clientVersion" : @"1.20261006.10.00", @"hl" : @"en", @"gl" : @"US" };
}

NSString *YTPlayerUserAgent(void) {
    return UserAgent;
}

static NSURLRequest *Request(NSString *clientID, NSDictionary *client, NSString *endpoint, NSString *visitorData,
                             NSDictionary *parameters) {
    NSMutableDictionary *visitor = [NSMutableDictionary dictionaryWithDictionary:client];
    [visitor setValue:visitorData forKey:@"visitorData"];
    NSMutableDictionary *body = [NSMutableDictionary dictionaryWithDictionary:parameters];
    [body setValue:@{ @"client" : visitor } forKey:@"context"];

    NSString *url = [NSString stringWithFormat:@"https://youtubei.googleapis.com/youtubei/v1/%@?prettyPrint=false", endpoint];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    [request setTimeoutInterval:20];
    [request setHTTPMethod:@"POST"];
    [request setHTTPBody:[NSJSONSerialization dataWithJSONObject:body options:0 error:NULL]];
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:UserAgent forHTTPHeaderField:@"User-Agent"];
    [request setValue:clientID forHTTPHeaderField:@"X-YouTube-Client-Name"];
    [request setValue:[client objectForKey:@"clientVersion"] forHTTPHeaderField:@"X-YouTube-Client-Version"];
    if (visitorData) [request setValue:visitorData forHTTPHeaderField:@"X-Goog-Visitor-Id"];
    return request;
}

NSURLRequest *YTVisitorRequest(void) {
    return Request(@"101", PlayerClient(), @"visitor_id", nil, @{});
}

NSString *YTVisitorDataFromReply(NSData *reply, NSError **error) {
    NSDictionary *json = YTJSONObject(reply, error);
    NSString *visitorData = YTValueAt(json, @"responseContext.visitorData", [NSString class]);
    if (json && !visitorData && error) *error = YTError(@"YouTube sent no visitor ID");
    return visitorData;
}

NSURLRequest *YTPlayerRequest(NSString *videoID, NSString *visitorData) {
    return Request(@"101", PlayerClient(), @"player", visitorData, @{
        @"videoId" : videoID,
        @"contentCheckOk" : [NSNumber numberWithBool:YES],
        @"racyCheckOk" : [NSNumber numberWithBool:YES],
    });
}

NSString *const YTChartsPage = @"FEmusic_charts";
NSString *const YTNewAlbumsPage = @"FEmusic_new_releases_albums";

static NSURLRequest *MusicRequest(NSString *endpoint, NSDictionary *parameters) {
    return Request(@"67", MusicClient(), endpoint, nil, parameters);
}

NSURLRequest *YTSearchRequest(NSString *query, YTFilter filter) {
    // YouTube's own codes for its filters.
    NSArray *codes = @[ @"EgWKAQIIAQ==", @"EgWKAQIYAQ==", @"EgWKAQIgAQ==", @"EgWKAQIoAQ==" ];
    return MusicRequest(@"search", @{ @"query" : query, @"params" : [codes objectAtIndex:filter] });
}

NSURLRequest *YTBrowseRequest(NSString *browseID) {
    return MusicRequest(@"browse", @{ @"browseId" : browseID });
}

NSURLRequest *YTRadioRequest(NSString *videoID) {
    return MusicRequest(@"next", @{
        @"videoId" : videoID,
        @"playlistId" : [@"RDAMVM" stringByAppendingString:videoID],
        @"isAudioOnly" : [NSNumber numberWithBool:YES],
    });
}

NSURLRequest *YTMoreRequest(NSURLRequest *request, NSString *continuation) {
    return MusicRequest([[request URL] lastPathComponent], @{ @"continuation" : continuation });
}
