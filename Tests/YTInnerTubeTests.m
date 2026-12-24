#import "YTInnerTube.h"
#import "YTTest.h"

static NSData *Data(NSString *string) {
    return [string dataUsingEncoding:NSUTF8StringEncoding];
}

static id Body(NSURLRequest *request) {
    NSData *body = [request HTTPBody];
    return body ? [NSJSONSerialization JSONObjectWithData:body options:0 error:NULL] : nil;
}

static void VisitorRequestIdentifiesAsVisionOS(void) {
    NSURLRequest *request = YTVisitorRequest();
    YTAssertEqual([[request URL] absoluteString], @"https://youtubei.googleapis.com/youtubei/v1/visitor_id?prettyPrint=false");
    YTAssertEqual([request HTTPMethod], @"POST");
    YTAssertEqual([request valueForHTTPHeaderField:@"Content-Type"], @"application/json");
    YTAssertEqual([request valueForHTTPHeaderField:@"User-Agent"], YTPlayerUserAgent());
    YTAssertEqual([request valueForHTTPHeaderField:@"X-YouTube-Client-Name"], @"101");
    YTAssertEqual([request valueForHTTPHeaderField:@"X-YouTube-Client-Version"], @"1.02");
    YTAssertEqual([Body(request) valueForKeyPath:@"context.client.clientName"], @"VISIONOS");
    YTAssertEqual([Body(request) valueForKeyPath:@"context.client.visitorData"], nil);
}

static void PlayerRequestCarriesVideoAndVisitor(void) {
    NSURLRequest *request = YTPlayerRequest(@"aqz-KE-bpKQ", @"visitor%3D");
    YTAssertEqual([[request URL] absoluteString], @"https://youtubei.googleapis.com/youtubei/v1/player?prettyPrint=false");
    YTAssertEqual([request valueForHTTPHeaderField:@"X-Goog-Visitor-Id"], @"visitor%3D");
    YTAssertEqual([Body(request) valueForKey:@"videoId"], @"aqz-KE-bpKQ");
    YTAssertEqual([Body(request) valueForKeyPath:@"context.client.visitorData"], @"visitor%3D");
    YTAssertEqual([Body(request) valueForKeyPath:@"context.client.clientName"], @"VISIONOS");
}

static void PlayerRequestAcceptsContentWarnings(void) {
    NSString *body = [[NSString alloc] initWithData:[YTPlayerRequest(@"aqz-KE-bpKQ", @"v") HTTPBody]
                                           encoding:NSUTF8StringEncoding];
    body = [body stringByReplacingOccurrencesOfString:@" " withString:@""];
    YTAssert([body rangeOfString:@"\"contentCheckOk\":true"].location != NSNotFound);
    YTAssert([body rangeOfString:@"\"racyCheckOk\":true"].location != NSNotFound);
}

static void SearchRequestAsksYouTubeMusicForSongs(void) {
    NSURLRequest *request = YTSearchRequest(@"big \"buck\" bunny", YTFilterSongs);
    YTAssertEqual([[request URL] path], @"/youtubei/v1/search");
    YTAssertEqual([request valueForHTTPHeaderField:@"X-YouTube-Client-Name"], @"67");
    YTAssertEqual([Body(request) valueForKeyPath:@"context.client.clientName"], @"WEB_REMIX");
    YTAssertEqual([Body(request) valueForKeyPath:@"context.client.deviceModel"], nil);
    YTAssertEqual([Body(request) valueForKey:@"query"], @"big \"buck\" bunny");
}

static void AsksForPagesOfYouTubeMusic(void) {
    YTAssertEqual([Body(YTSearchRequest(@"a", YTFilterPlaylists)) valueForKey:@"params"], @"EgWKAQIoAQ==");
    YTAssertEqual([Body(YTBrowseRequest(@"VL1")) valueForKey:@"browseId"], @"VL1");
    NSURLRequest *radio = YTRadioRequest(@"abc");
    YTAssertEqual([[radio URL] path], @"/youtubei/v1/next");
    YTAssertEqual([Body(radio) valueForKey:@"playlistId"], @"RDAMVMabc");
    NSURLRequest *more = YTMoreRequest(radio, @"token");
    YTAssertEqual([[more URL] path], @"/youtubei/v1/next");
    YTAssertEqual([Body(more) valueForKey:@"continuation"], @"token");
    YTAssertEqual([Body(more) valueForKey:@"videoId"], nil);
}

static void ReadsTheVisitorID(void) {
    NSError *error = nil;
    YTAssertEqual(YTVisitorDataFromReply(Data(@"{\"responseContext\":{\"visitorData\":\"v\"}}"), &error), @"v");
    YTAssertEqual(error, nil);
    YTAssertEqual(YTVisitorDataFromReply(Data(@"{}"), &error), nil);
    YTAssertEqual([error localizedDescription], @"YouTube sent no visitor ID");
}

void YTRunInnerTubeTests(void) {
    VisitorRequestIdentifiesAsVisionOS();
    PlayerRequestCarriesVideoAndVisitor();
    PlayerRequestAcceptsContentWarnings();
    SearchRequestAsksYouTubeMusicForSongs();
    AsksForPagesOfYouTubeMusic();
    ReadsTheVisitorID();
}
