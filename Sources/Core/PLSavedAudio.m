#import "PLSavedAudio.h"

#import "YTJSON.h"

NSArray *PLPiecesOfPlaylist(NSString *playlist, NSURL *address, NSError **error) {
    NSString *problem = nil;
    NSMutableArray *pieces = [NSMutableArray array];
    if (![playlist hasPrefix:@"#EXTM3U"]) problem = @"This is no playlist";
    for (NSString *raw in [playlist componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *line = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([line hasPrefix:@"#EXT-X-KEY:"] && [line rangeOfString:@"METHOD=NONE"].location == NSNotFound) problem = @"The song is protected";
        if ([line hasPrefix:@"#EXT-X-MAP:"]) problem = @"The song has a format that cannot be saved";
        if ([line length] == 0 || [line hasPrefix:@"#"]) continue;
        NSURL *piece = [[NSURL URLWithString:line relativeToURL:address] absoluteURL];
        if (piece) [pieces addObject:piece];
    }
    if (!problem && [playlist rangeOfString:@"#EXT-X-ENDLIST"].location == NSNotFound) problem = @"The song is still being broadcast";
    if (!problem && [pieces count] == 0) problem = @"The playlist is empty";
    if (problem && error) *error = YTError(problem);
    return problem ? nil : pieces;
}

static const double Rates[] = { 96000, 88200, 64000, 48000, 44100, 32000, 24000, 22050, 16000, 12000, 11025, 8000, 7350 };
static const uint32_t SamplesInFrame = 1024;

// MP4 consists of boxes: a length, a type of four letters, and contents, often more boxes.

static void Add32(NSMutableData *data, uint32_t value) {
    uint8_t bytes[] = { value >> 24, value >> 16, value >> 8, value };
    [data appendBytes:bytes length:4];
}

static void Add16(NSMutableData *data, uint32_t value) {
    uint8_t bytes[] = { value >> 8, value };
    [data appendBytes:bytes length:2];
}

static void AddZeros(NSMutableData *data, NSUInteger count) {
    [data increaseLengthBy:count];
}

static NSMutableData *Box(const char *type, NSArray *contents) {
    NSMutableData *box = [NSMutableData data];
    NSUInteger length = 8;
    for (NSData *part in contents) length += [part length];
    Add32(box, (uint32_t)length);
    [box appendBytes:type length:4];
    for (NSData *part in contents) [box appendData:part];
    return box;
}

/// Numbers of 32 bits, one after the other.
static NSData *Numbers(const uint32_t *values, NSUInteger count) {
    NSMutableData *data = [NSMutableData data];
    for (NSUInteger i = 0; i < count; i++) Add32(data, values[i]);
    return data;
}

#define NUMBERS(...) Numbers((const uint32_t[]){ __VA_ARGS__ }, sizeof((uint32_t[]){ __VA_ARGS__ }) / 4)

static NSData *Tag(const char *type, uint32_t kind, NSData *value) {
    return Box(type, @[ Box("data", @[ NUMBERS(kind, 0), value ]) ]);
}

@interface PLSavedAudio ()
@property (nonatomic, strong) NSMutableData *sound;
/// The length of each frame, as numbers of 32 bits in the order MP4 wants.
@property (nonatomic, strong) NSMutableData *sizes;
@end

@implementation PLSavedAudio
@synthesize sound = _sound;
@synthesize sizes = _sizes;

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    self.sound = [NSMutableData data];
    self.sizes = [NSMutableData data];
    return self;
}

- (BOOL)addPiece:(NSData *)piece error:(NSError **)error {
    const uint8_t *bytes = [piece bytes];
    NSUInteger length = [piece length], at = 0;
    while (length - at >= 10 && memcmp(bytes + at, "ID3", 3) == 0) {
        const uint8_t *size = bytes + at + 6;
        NSUInteger tag = 10 + (((NSUInteger)(size[0] & 127) << 21) | ((size[1] & 127) << 14) | ((size[2] & 127) << 7) | (size[3] & 127));
        at = MIN(length, at + tag);
    }
    BOOL isGood = length > at;
    while (isGood && at < length) {
        const uint8_t *frame = bytes + at;
        if (length - at < 7 || frame[0] != 0xff || (frame[1] & 0xf6) != 0xf0) {
            isGood = NO;
            break;
        }
        NSUInteger header = frame[1] & 1 ? 7 : 9;
        NSUInteger whole = ((frame[3] & 3) << 11) | (frame[4] << 3) | (frame[5] >> 5);
        NSUInteger profile = (frame[2] >> 6) + 1, rateIndex = (frame[2] >> 2) & 15;
        NSUInteger channels = ((frame[2] & 1) << 2) | (frame[3] >> 6);
        BOOL isFirst = [self.sizes length] == 0;
        BOOL fits = isFirst || (profile == _profile && rateIndex == _rateIndex && channels == _channels);
        // Several blocks in one frame would each need an entry of their own. YouTube does not send that.
        if (whole <= header || whole > length - at || rateIndex > 12 || channels == 0 || (frame[6] & 3) || !fits) {
            isGood = NO;
            break;
        }
        _profile = profile;
        _rateIndex = rateIndex;
        _channels = channels;
        [self.sound appendBytes:frame + header length:whole - header];
        Add32(self.sizes, (uint32_t)(whole - header));
        at += whole;
    }
    if (!isGood && error) *error = YTError(@"The song has a format that cannot be saved");
    return isGood;
}

- (NSUInteger)frameCount {
    return [self.sizes length] / 4;
}

- (double)duration {
    return [self frameCount] ? [self frameCount] * SamplesInFrame / Rates[_rateIndex] : 0;
}

/// Says how the sound is encoded: "esds", whose contents are again nested, each with a tag and a length.
- (NSData *)decoderDescription {
    uint8_t config[] = { _profile << 3 | _rateIndex >> 1, (_rateIndex & 1) << 7 | _channels << 3 };
    uint32_t rate = (uint32_t)([self.sound length] * 8 / MAX([self duration], 0.001));
    NSMutableData *data = [NSMutableData data];
    AddZeros(data, 4);
    const uint8_t start[] = { 0x03, 25, 0, 0, 0, 0x04, 17, 0x40, 0x15, 0, 0, 0 };
    [data appendBytes:start length:sizeof(start)];
    Add32(data, rate);
    Add32(data, rate);
    const uint8_t middle[] = { 0x05, 2 };
    [data appendBytes:middle length:2];
    [data appendBytes:config length:2];
    const uint8_t end[] = { 0x06, 1, 2 };
    [data appendBytes:end length:3];
    return Box("esds", @[ data ]);
}

- (NSData *)headerWithSoundAt:(uint32_t)soundStart tags:(NSData *)tags {
    uint32_t frames = (uint32_t)[self frameCount], rate = (uint32_t)Rates[_rateIndex], length = frames * SamplesInFrame;
    uint32_t one = 0x10000;
    NSData *matrix = NUMBERS(one, 0, 0, 0, one, 0, 0, 0, 0x40000000);

    NSMutableData *entry = [NSMutableData data];
    AddZeros(entry, 6);
    Add16(entry, 1);
    AddZeros(entry, 8);
    Add16(entry, (uint32_t)_channels);
    Add16(entry, 16);
    AddZeros(entry, 4);
    Add32(entry, rate < 65536 ? rate << 16 : 0);
    NSData *description = Box("stsd", @[ NUMBERS(0, 1), Box("mp4a", @[ entry, [self decoderDescription] ]) ]);

    // All frames are in one chunk each second or so, which is what players expect.
    uint32_t inChunk = 43, chunks = (frames + inChunk - 1) / inChunk, last = frames - (chunks - 1) * inChunk;
    NSMutableData *offsets = [NSMutableData data];
    Add32(offsets, 0);
    Add32(offsets, chunks);
    const uint8_t *sizes = [self.sizes bytes];
    uint32_t at = soundStart;
    for (uint32_t i = 0; i < frames; i++) {
        if (i % inChunk == 0) Add32(offsets, at);
        at += (uint32_t)sizes[i * 4] << 24 | sizes[i * 4 + 1] << 16 | sizes[i * 4 + 2] << 8 | sizes[i * 4 + 3];
    }
    NSData *chunkSizes = last == inChunk || chunks == 1 ? NUMBERS(0, 1, 1, chunks == 1 ? last : inChunk, 1)
                                                        : NUMBERS(0, 2, 1, inChunk, 1, chunks, last, 1);
    NSData *table = Box("stbl", @[
        description,
        Box("stts", @[ NUMBERS(0, 1, frames, SamplesInFrame) ]),
        Box("stsc", @[ chunkSizes ]),
        Box("stsz", @[ NUMBERS(0, 0, frames), self.sizes ]),
        Box("stco", @[ offsets ]),
    ]);
    NSData *media = Box("minf", @[
        Box("smhd", @[ NUMBERS(0, 0) ]),
        Box("dinf", @[ Box("dref", @[ NUMBERS(0, 1), Box("url ", @[ NUMBERS(1) ]) ]) ]),
        table,
    ]);
    NSMutableData *handler = [NSMutableData dataWithData:NUMBERS(0, 0)];
    [handler appendBytes:"soun" length:4];
    AddZeros(handler, 13);
    NSData *track = Box("trak", @[
        Box("tkhd", @[ NUMBERS(7, 0, 0, 1, 0, length, 0, 0, 0, 0x01000000), matrix, NUMBERS(0, 0) ]),
        // 0x55c4 is "no language given".
        Box("mdia", @[ Box("mdhd", @[ NUMBERS(0, 0, 0, rate, length, 0x55c40000) ]), Box("hdlr", @[ handler ]), media ]),
    ]);
    NSData *movie = Box("mvhd", @[ NUMBERS(0, 0, 0, rate, length, one, 0x01000000, 0, 0), matrix, NUMBERS(0, 0, 0, 0, 0, 0, 2) ]);
    return Box("moov", @[ movie, track, tags ]);
}

- (NSData *)fileWithTitle:(NSString *)title artist:(NSString *)artist album:(NSString *)album cover:(NSData *)cover {
    if ([self frameCount] == 0) return nil;
    NSMutableArray *list = [NSMutableArray array];
    if (title) [list addObject:Tag("\xa9nam", 1, [title dataUsingEncoding:NSUTF8StringEncoding])];
    if (artist) [list addObject:Tag("\xa9" "ART", 1, [artist dataUsingEncoding:NSUTF8StringEncoding])];
    if (album) [list addObject:Tag("\xa9" "alb", 1, [album dataUsingEncoding:NSUTF8StringEncoding])];
    if (cover) [list addObject:Tag("covr", 13, cover)];
    NSMutableData *handler = [NSMutableData dataWithData:NUMBERS(0, 0)];
    [handler appendBytes:"mdirappl" length:8];
    AddZeros(handler, 9);
    NSData *tags = Box("udta", @[ Box("meta", @[ NUMBERS(0), Box("hdlr", @[ handler ]), Box("ilst", list) ]) ]);

    NSMutableData *file = [NSMutableData dataWithData:Box("ftyp", @[ [@"M4A \0\0\0\0M4A mp42isom" dataUsingEncoding:NSISOLatin1StringEncoding] ])];
    // The header says where the sound begins, which depends on the header's own length: that does not change.
    NSUInteger headerLength = [[self headerWithSoundAt:0 tags:tags] length];
    uint32_t soundStart = (uint32_t)([file length] + headerLength + 8);
    [file appendData:[self headerWithSoundAt:soundStart tags:tags]];
    Add32(file, (uint32_t)[self.sound length] + 8);
    [file appendBytes:"mdat" length:4];
    [file appendData:self.sound];
    return file;
}

@end
