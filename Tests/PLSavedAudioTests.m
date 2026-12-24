#import "PLSavedAudio.h"
#import "YTTest.h"

static NSString *Pieces(NSString *playlist, NSError **error) {
    NSArray *pieces = PLPiecesOfPlaylist(playlist, [NSURL URLWithString:@"https://m.test/a/list.m3u8"], error);
    return [[pieces valueForKey:@"absoluteString"] componentsJoinedByString:@" "];
}

static void ReadsPlaylists(void) {
    NSError *error = nil;
    YTAssertEqual(Pieces(@"#EXTM3U\r\n#EXTINF:5.0,\r\n1.aac\r\n#EXTINF:5,\nhttps://n.test/2.aac\n#EXT-X-ENDLIST\n", &error),
                  @"https://m.test/a/1.aac https://n.test/2.aac");
    YTAssertEqual(error, nil);
    YTAssertEqual(Pieces(@"#EXTM3U\n#EXTINF:5,\n1.aac\n", &error), nil);
    YTAssertEqual([error localizedDescription], @"The song is still being broadcast");
    YTAssertEqual(Pieces(@"#EXTM3U\n#EXT-X-KEY:METHOD=AES-128,URI=\"k\"\n1.aac\n#EXT-X-ENDLIST", &error), nil);
    YTAssertEqual([error localizedDescription], @"The song is protected");
    YTAssertEqual(Pieces(@"#EXTM3U\n#EXT-X-ENDLIST", &error), nil);
    YTAssertEqual(Pieces(@"<html>", NULL), nil);
}

/// A frame of AAC-LC, 44.1 kHz, stereo, whose contents are `count` times the letter "x".
static NSData *Frame(NSUInteger count) {
    NSUInteger length = count + 7;
    uint8_t header[] = { 0xff, 0xf1, 0x50, 0x80 | (uint8_t)(length >> 11), (uint8_t)(length >> 3), (uint8_t)(length << 5) | 0x1f, 0xfc };
    NSMutableData *frame = [NSMutableData dataWithBytes:header length:7];
    for (NSUInteger i = 0; i < count; i++) [frame appendBytes:"x" length:1];
    return frame;
}

static NSData *Piece(NSUInteger frames) {
    NSMutableData *piece = [NSMutableData dataWithBytes:"ID3\x04\x00\x00\x00\x00\x00\x03tag" length:13];
    for (NSUInteger i = 0; i < frames; i++) [piece appendData:Frame(20 + i)];
    return piece;
}

static uint32_t NumberAfter(NSData *file, const char *name, NSUInteger skip) {
    NSRange range = [file rangeOfData:[NSData dataWithBytes:name length:4] options:0 range:NSMakeRange(0, [file length])];
    if (range.location == NSNotFound) return 0;
    const uint8_t *bytes = (const uint8_t *)[file bytes] + NSMaxRange(range) + skip;
    return (uint32_t)bytes[0] << 24 | bytes[1] << 16 | bytes[2] << 8 | bytes[3];
}

static void JoinsPieces(void) {
    PLSavedAudio *audio = [[PLSavedAudio alloc] init];
    YTAssertEqual([audio fileWithTitle:nil artist:nil album:nil cover:nil], nil);
    NSError *error = nil;
    YTAssert([audio addPiece:Piece(50) error:&error]);
    YTAssert([audio addPiece:Piece(50) error:&error]);
    YTAssert([audio duration] > 2.32 && [audio duration] < 2.33);
    NSData *file = [audio fileWithTitle:@"T\u00eft" artist:@"A" album:@"B" cover:[NSData dataWithBytes:"jpg" length:3]];
    YTAssert(memcmp([file bytes] + 4, "ftypM4A ", 8) == 0);
    YTAssert(NumberAfter(file, "stsz", 8) == 100);
    YTAssert(NumberAfter(file, "stsz", 12) == 20);
    // Three chunks of 43, 43 and 14 frames. The first one begins right after "mdat", the second 43 frames later.
    YTAssert(NumberAfter(file, "stco", 4) == 3);
    uint32_t sound = NumberAfter(file, "stco", 8);
    YTAssert(memcmp([file bytes] + sound - 4, "mdat", 4) == 0);
    YTAssert(NumberAfter(file, "stco", 12) == sound + 43 * 20 + 43 * 42 / 2);
    YTAssert([file length] == sound + 2 * (50 * 20 + 50 * 49 / 2));
    YTAssert([file rangeOfData:[@"T\u00eft" dataUsingEncoding:NSUTF8StringEncoding] options:0 range:NSMakeRange(0, sound)].length == 4);
}

static void RefusesOtherFormats(void) {
    NSMutableData *cut = [NSMutableData dataWithData:Piece(2)];
    [cut setLength:[cut length] - 1];
    NSArray *bad = @[ [NSData data], [NSData dataWithBytes:"G@\x11\x10garbage" length:11], cut, [NSData dataWithBytes:"ID3\x04\x00\x00\x00\x00\x7f\x7f" length:10] ];
    for (NSData *piece in bad) {
        NSError *error = nil;
        YTAssert(![[[PLSavedAudio alloc] init] addPiece:piece error:&error]);
        YTAssertEqual([error localizedDescription], @"The song has a format that cannot be saved");
    }
}

void YTRunSavedAudioTests(void) {
    ReadsPlaylists();
    JoinsPieces();
    RefusesOtherFormats();
}
