#import "PLTestViewController.h"

#import <MediaPlayer/MediaPlayer.h>

#import "PLExpiry.h"
#import "PLPlayer.h"
#import "PLReport.h"
#import "PLStreamLoader.h"
#import "YTInnerTube.h"
#import "YTSong.h"

typedef NS_ENUM(NSInteger, PLSection) { PLSectionInstall, PLSectionPhone, PLSectionYouTube, PLSectionCount };

/// How many songs the automatic test plays.
static const NSUInteger TestLength = 5;

@interface PLTestViewController () <UISearchBarDelegate>
@property (nonatomic, strong) PLPlayer *player;
@property (nonatomic, copy) NSString *expiryText;
@property (nonatomic, copy) NSString *filesText;
@property (nonatomic, copy) NSString *phoneText;
@property (nonatomic, copy) NSArray<PLTrack *> *phoneTracks;
@property (nonatomic, copy) NSString *searchText;
@property (nonatomic, copy) NSArray<PLTrack *> *foundTracks;
@property (nonatomic, strong) PLTrack *shownTrack;
@property (nonatomic, strong) UILabel *nowPlayingLabel;
@property (nonatomic, strong) UIBarButtonItem *playItem;
@end

@implementation PLTestViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Music Test";
    self.phoneText = @"Tap to read the Music app's songs";
    self.searchText = @"Search for songs above";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Send report"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(sendReport)];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.tableView.estimatedRowHeight = 50;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    [self checkInstallation];

    UISearchBar *searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 50)];
    searchBar.placeholder = @"Search YouTube Music";
    searchBar.delegate = self;
    self.tableView.tableHeaderView = searchBar;

    self.player = [[PLPlayer alloc] init];
    __weak typeof(self) weakSelf = self;
    self.player.onChange = ^{ [weakSelf playerDidChange]; };
    [self makeToolbar];
    [self playerDidChange];
}

- (void)makeToolbar {
    self.nowPlayingLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 190, 40)];
    self.nowPlayingLabel.font = [UIFont systemFontOfSize:12];
    self.nowPlayingLabel.numberOfLines = 2;
    self.playItem = [[UIBarButtonItem alloc] initWithTitle:@"Pause" style:UIBarButtonItemStylePlain target:self.player action:@selector(togglePlaying)];
    self.toolbarItems = @[
        [[UIBarButtonItem alloc] initWithCustomView:self.nowPlayingLabel],
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:NULL],
        self.playItem,
        [[UIBarButtonItem alloc] initWithTitle:@"Next" style:UIBarButtonItemStylePlain target:self.player action:@selector(playNext)],
    ];
    self.navigationController.toolbarHidden = NO;
}

- (void)playerDidChange {
    PLTrack *track = self.player.track;
    self.nowPlayingLabel.text = track ? [NSString stringWithFormat:@"%@\n%@", track.title, track.result ?: @""] : @"Nothing is playing";
    self.playItem.title = self.player.wantsToPlay ? @"Pause" : @"Play";
    if (track != self.shownTrack) {
        self.shownTrack = track; // The song before got its result, which may need more lines.
        return [self.tableView reloadData];
    }
    for (UITableViewCell *cell in self.tableView.visibleCells) {
        [self fillCell:cell atIndexPath:[self.tableView indexPathForCell:cell]];
    }
}

- (void)sendReport {
    UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[ PLReportURL() ] applicationActivities:nil];
    [self presentViewController:sheet animated:YES completion:nil];
}

#pragma mark - Test 1: staying installed

- (void)checkInstallation {
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.dateStyle = NSDateFormatterMediumStyle;
    formatter.timeStyle = NSDateFormatterShortStyle;

    NSData *profile = [NSData dataWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"embedded" ofType:@"mobileprovision"]];
    NSDate *expiry = PLExpiryFromProfile(profile);
    self.expiryText = expiry ? [NSString stringWithFormat:@"Opens until %@ (%.1f days left)", [formatter stringFromDate:expiry],
                                                          expiry.timeIntervalSinceNow / 86400]
                             : @"The app does not know when it expires";

    // Written once and then only counted, so that it shows whether files survive a renewal.
    NSURL *file = [[PLReportURL() URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"first-opened.plist"];
    NSDictionary *kept = [NSDictionary dictionaryWithContentsOfURL:file];
    NSDate *first = kept[@"date"] ?: [NSDate date];
    NSInteger count = [kept[@"count"] integerValue] + 1;
    BOOL saved = [@{ @"date" : first, @"count" : @(count) } writeToURL:file atomically:YES];
    self.filesText = saved ? [NSString stringWithFormat:@"Files kept since %@, opened %ld times", [formatter stringFromDate:first], (long)count]
                           : @"The app could not write a file";

    UIDevice *device = [UIDevice currentDevice];
    PLLog(@"--- Music Test %@ on iOS %@ ---", [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"], device.systemVersion);
    PLLog(@"%@. %@", self.expiryText, self.filesText);
}

#pragma mark - Test 2: the Music app

- (void)readPhone {
    self.phoneText = @"Reading…";
    [self.tableView reloadData];
    [MPMediaLibrary requestAuthorization:^(MPMediaLibraryAuthorizationStatus status) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (status == MPMediaLibraryAuthorizationStatusAuthorized) {
                [self listPhoneSongs];
            } else {
                self.phoneText = @"Not allowed. Turn it on in Settings, Music Test";
            }
            PLLog(@"Music app: %@", self.phoneText);
            [self.tableView reloadData];
        });
    }];
}

- (void)listPhoneSongs {
    NSArray<MPMediaItem *> *items = [MPMediaQuery songsQuery].items;
    NSMutableArray *tracks = [NSMutableArray array];
    NSUInteger protected = 0, inCloud = 0;
    for (MPMediaItem *item in items) {
        if (item.hasProtectedAsset) protected++;
        if (item.isCloudItem) inCloud++;
        if (!item.assetURL) continue;
        PLTrack *track = [[PLTrack alloc] init];
        track.title = item.title ?: @"No title";
        track.artist = item.artist;
        track.fileURL = item.assetURL;
        [tracks addObject:track];
    }
    self.phoneTracks = tracks;
    self.phoneText = [NSString stringWithFormat:@"%lu songs: %lu can be played, %lu protected, %lu in the cloud", (unsigned long)items.count,
                                                (unsigned long)tracks.count, (unsigned long)protected, (unsigned long)inCloud];
}

#pragma mark - Test 3: YouTube Music

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    NSString *query = searchBar.text;
    self.searchText = @"Searching…";
    self.foundTracks = nil;
    [self.tableView reloadData];
    PLSend(YTSongSearchRequest(query), ^(NSData *data, NSError *error) {
        if (![query isEqualToString:searchBar.text]) return; // A late answer to an earlier search.
        NSArray<YTSong *> *songs = data ? YTSongsFromReply(data, &error) : nil;
        NSMutableArray *tracks = [NSMutableArray array];
        for (YTSong *song in songs) {
            PLTrack *track = [[PLTrack alloc] init];
            track.title = song.title;
            track.artist = song.artist;
            track.videoID = song.videoID;
            [tracks addObject:track];
        }
        self.foundTracks = tracks;
        self.searchText = !songs ? PLDescribe(error) : songs.count ? nil : @"Nothing found";
        PLLog(@"Search: %@", self.searchText ?: [NSString stringWithFormat:@"%lu songs", (unsigned long)songs.count]);
        [self.tableView reloadData];
    });
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return PLSectionCount;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[ @"1. Staying installed", @"2. Your Music app", @"3. YouTube Music" ][section];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == PLSectionInstall) return 2;
    if (section == PLSectionPhone) return self.phoneTracks.count ? 2 : 1;
    return 1 + self.foundTracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"cell"]
                                ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"cell"];
    cell.textLabel.numberOfLines = 0;
    cell.textLabel.font = [UIFont systemFontOfSize:15];
    cell.detailTextLabel.numberOfLines = 0;
    cell.detailTextLabel.textColor = [UIColor darkGrayColor];
    [self fillCell:cell atIndexPath:indexPath];
    return cell;
}

- (void)fillCell:(UITableViewCell *)cell atIndexPath:(NSIndexPath *)indexPath {
    NSString *text = nil, *detail = nil;
    BOOL isButton = NO;
    if (indexPath.section == PLSectionInstall) {
        text = indexPath.row == 0 ? self.expiryText : self.filesText;
    } else if (indexPath.section == PLSectionPhone) {
        isButton = indexPath.row == 1 || !self.phoneTracks.count;
        text = indexPath.row == 0 ? self.phoneText : @"Play them, in random order";
    } else if (indexPath.row == 0) {
        isButton = self.foundTracks.count > 0;
        text = isButton ? [NSString stringWithFormat:@"Test: play the first %lu in full", (unsigned long)MIN(TestLength, self.foundTracks.count)]
                        : self.searchText;
    } else if ((NSUInteger)indexPath.row <= self.foundTracks.count) {
        PLTrack *track = self.foundTracks[indexPath.row - 1];
        text = track.title;
        detail = track.result ?: track.artist;
    }
    cell.textLabel.text = text;
    cell.textLabel.textColor = isButton ? self.view.tintColor : [UIColor blackColor];
    cell.detailTextLabel.text = detail;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == PLSectionPhone) {
        if (indexPath.row == 0) return [self readPhone];
        NSMutableArray *tracks = [self.phoneTracks mutableCopy];
        for (NSUInteger i = tracks.count; i > 1; i--) [tracks exchangeObjectAtIndex:i - 1 withObjectAtIndex:arc4random_uniform((uint32_t)i)];
        [self.player playTracks:tracks];
    } else if (indexPath.section == PLSectionYouTube && self.foundTracks.count) {
        NSRange range = indexPath.row == 0 ? NSMakeRange(0, MIN(TestLength, self.foundTracks.count)) : NSMakeRange(indexPath.row - 1, 1);
        PLLog(@"YouTube test with %lu songs", (unsigned long)range.length);
        [self.player playTracks:[self.foundTracks subarrayWithRange:range]];
    }
}

@end
