#import "YTPlayerInfo.h"

#import "YTInnerTube.h"
#import "YTJSON.h"

#include <math.h>

@implementation YTPlayerInfo
@synthesize playlistURL = _playlistURL;
@synthesize audioTrackID = _audioTrackID;
@synthesize loudness = _loudness;
@synthesize bitsPerSecond = _bitsPerSecond;
@end

double YTVolumeForLoudness(double loudness) {
    return loudness > 0 ? pow(10, -MIN(loudness, 20) / 20) : 1;
}

/// Whether a format's `xtags` say that it is the original sound and not a dub.
/// They are pairs of names and values, as a protobuf in URL-safe Base64.
static BOOL IsOriginal(NSString *xtags) {
    NSString *base64 = [xtags stringByReplacingOccurrencesOfString:@"-" withString:@"+"];
    base64 = [base64 stringByReplacingOccurrencesOfString:@"_" withString:@"/"];
    base64 = [base64 stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"="]];
    base64 = [base64 stringByPaddingToLength:([base64 length] + 3) / 4 * 4 withString:@"=" startingAtIndex:0];
    NSData *tags = base64 ? [[NSData alloc] initWithBase64EncodedString:base64 options:0] : nil;
    // Each name and value follows a byte for its field and one for its length.
    NSData *pair = [@"acont\x12\x08original" dataUsingEncoding:NSUTF8StringEncoding];
    return tags && [tags rangeOfData:pair options:0 range:NSMakeRange(0, [tags length])].location != NSNotFound;
}

static NSString *OriginalAudioTrackID(NSDictionary *json) {
    NSString *defaultTrack = nil;
    for (id format in YTValueAt(json, @"streamingData.adaptiveFormats", [NSArray class])) {
        NSString *track = YTValueAt(format, @"audioTrack.id", [NSString class]);
        if (!track) continue;
        if (IsOriginal(YTValueAt(format, @"xtags", [NSString class]))) return track;
        if ([YTValueAt(format, @"audioTrack.audioIsDefault", [NSNumber class]) boolValue]) defaultTrack = track;
    }
    return defaultTrack;
}

static const NSInteger BotCheck = 2;

BOOL YTIsBotCheck(NSError *error) {
    return [[error domain] isEqualToString:YTInnerTubeErrorDomain] && [error code] == BotCheck;
}

YTPlayerInfo *YTPlayerInfoFromReply(NSData *reply, NSError **error) {
    NSDictionary *json = YTJSONObject(reply, error);
    if (!json) return nil;

    NSString *status = YTValueAt(json, @"playabilityStatus.status", [NSString class]) ?: @"Unknown status";
    NSString *playlist = YTValueAt(json, @"streamingData.hlsManifestUrl", [NSString class]);
    NSString *problem = nil;
    BOOL isBotCheck = NO;
    if (![status isEqualToString:@"OK"]) {
        NSString *reason = YTValueAt(json, @"playabilityStatus.reason", [NSString class]);
        problem = [NSString stringWithFormat:@"%@: %@", status, reason ?: @"no reason given"];
        // Songs for adults also want a login, but say so, and only they are refused.
        isBotCheck = [status isEqualToString:@"LOGIN_REQUIRED"] && (!reason || [reason rangeOfString:@"bot"].length);
    } else if (!playlist) {
        problem = @"YouTube sent no HLS playlist";
    }
    if (problem) {
        if (error && isBotCheck) {
            *error = [NSError errorWithDomain:YTInnerTubeErrorDomain code:BotCheck userInfo:@{ NSLocalizedDescriptionKey : problem }];
        } else if (error) {
            *error = YTError(problem);
        }
        return nil;
    }

    YTPlayerInfo *info = [[YTPlayerInfo alloc] init];
    info.playlistURL = [NSURL URLWithString:playlist];
    info.audioTrackID = OriginalAudioTrackID(json);
    for (id format in YTValueAt(json, @"streamingData.adaptiveFormats", [NSArray class])) {
        // 140 is the AAC sound that we play.
        if ([YTValueAt(format, @"itag", [NSNumber class]) integerValue] != 140) continue;
        info.loudness = [YTValueAt(format, @"loudnessDb", [NSNumber class]) doubleValue];
        info.bitsPerSecond = [(YTValueAt(format, @"averageBitrate", [NSNumber class]) ?: YTValueAt(format, @"bitrate", [NSNumber class])) doubleValue];
    }
    return info;
}

/// The value of an attribute in an HLS line, without quotes. Nil if it is missing.
static NSString *Attribute(NSString *line, NSString *name) {
    NSString *pattern = [NSString stringWithFormat:@"(?<=[:,]%@=)(\"[^\"]*\"|[^,]*)", name];
    NSRange range = [line rangeOfString:pattern options:NSRegularExpressionSearch];
    if (range.location == NSNotFound) return nil;
    NSCharacterSet *quotes = [NSCharacterSet characterSetWithCharactersInString:@"\""];
    return [[line substringWithRange:range] stringByTrimmingCharactersInSet:quotes];
}

NSURL *YTSoundPlaylistURL(NSString *master, NSURL *masterURL, NSString *audioTrackID) {
    NSString *best = nil;
    NSInteger bestScore = -1;
    for (NSString *line in [master componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        if (![line hasPrefix:@"#EXT-X-MEDIA:"] || ![Attribute(line, @"TYPE") isEqualToString:@"AUDIO"]) continue;
        NSString *address = Attribute(line, @"URI");
        if ([address length] == 0) continue;
        // The right language matters more than the quality. Group 234 is the better of YouTube's two AAC versions.
        NSInteger score = 0;
        if (audioTrackID && [Attribute(line, @"YT-EXT-AUDIO-CONTENT-ID") isEqualToString:audioTrackID]) score += 2;
        if ([Attribute(line, @"GROUP-ID") isEqualToString:@"234"]) score += 1;
        if (score > bestScore) {
            best = address;
            bestScore = score;
        }
    }
    return best ? [[NSURL URLWithString:best relativeToURL:masterURL] absoluteURL] : nil;
}
