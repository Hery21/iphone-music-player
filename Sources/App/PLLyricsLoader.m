#import "PLLyricsLoader.h"

#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

#import "PLLyrics.h"
#import "PLReport.h"
#import "PLSong.h"
#import "PLStore.h"
#import "PLStreamLoader.h"

static NSURL *KeptFile(PLSong *song) {
    NSMutableCharacterSet *allowed = [NSMutableCharacterSet alphanumericCharacterSet];
    [allowed addCharactersInString:@"-_"];
    NSString *name = [song.songID stringByAddingPercentEncodingWithAllowedCharacters:allowed];
    return [[[PLStore shared] folderNamed:@"Lyrics"] URLByAppendingPathComponent:[name stringByAppendingString:@".lrc"]];
}

void PLLoadLyrics(PLSong *song, void (^completion)(NSArray *lines, NSString *problem)) {
    PLStore *store = [PLStore shared];
    MPMediaItem *item = [store musicItemOfSong:song];
    NSURL *file = [store localURLOfSong:song], *keptFile = KeptFile(song);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *kept = [NSString stringWithContentsOfURL:keptFile encoding:NSUTF8StringEncoding error:NULL];
        // Songs saved by this app have none inside.
        NSString *own = kept ?: item.lyrics ?: (file && !song.videoID ? [AVURLAsset URLAssetWithURL:file options:nil].lyrics : nil);
        NSArray *ownLines = PLLyricsFromText(own);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (ownLines.count) return completion(ownLines, nil);
            PLSend(PLLyricsRequest(song.title, song.artist), ^(NSData *data, NSError *error) {
                NSString *text = data ? PLLyricsTextFromReply(data, song.duration) : nil;
                NSArray *lines = PLLyricsFromText(text);
                if (error) PLLog(@"Lyrics: %@", PLDescribe(error));
                if (!lines.count) return completion(@[], error ? @"The lyrics could not be loaded." : @"Nobody has written down the lyrics of this song yet.");
                [text writeToURL:keptFile atomically:YES encoding:NSUTF8StringEncoding error:NULL];
                completion(lines, nil);
            });
        });
    });
}
