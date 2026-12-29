#import "PLRootViewController.h"

#import "PLLibrary.h"
#import "PLLyricsLoader.h"
#import "PLPlayer.h"
#import "PLSettings.h"
#import "PLSong.h"
#import "PLStore.h"
#import "PLClassicLook.h"
#import "PLTapeLook.h"
#import "PLWheelLook.h"

@interface PLRootViewController ()
@property (nonatomic, strong) PLPages *pages;
/// For each tab, the pages that are open, the last one on top.
@property (nonatomic, copy) NSArray<NSMutableArray<PLPage *> *> *stacks;
@property (nonatomic) NSInteger tab;
@property (nonatomic, strong) PLPage *upNext;
/// Options that are open over the page, the last one on top.
@property (nonatomic, strong) NSMutableArray<PLPage *> *sheets;
@property (nonatomic, strong) PLLook *look;
@property (nonatomic, copy) NSArray *lyrics;
@property (nonatomic, copy) NSString *lyricsNote;
/// The song that `lyrics` belongs to.
@property (nonatomic, strong) PLSong *lyricsSong;
@property (nonatomic, strong) UILabel *message;
@property (nonatomic) BOOL needsReload;
@end

/// The place of the menu's pages, after those of the tabs.
static const NSInteger MenuTab = 4;

@implementation PLRootViewController
@synthesize screen = _screen;

- (void)viewDidLoad {
    [super viewDidLoad];
    self.pages = [[PLPages alloc] initWithNavigator:self];
    self.lyrics = @[];
    self.sheets = [NSMutableArray array];
    self.stacks = @[
        [NSMutableArray arrayWithObject:[self.pages songsPage]], [NSMutableArray arrayWithObject:[self.pages playlistsPage]],
        [NSMutableArray arrayWithObject:[self.pages searchPage]], [NSMutableArray arrayWithObject:[self.pages settingsPage]],
        [NSMutableArray arrayWithObject:[self.pages menuPage]]
    ];
    self.message = [[UILabel alloc] init];
    self.message.textAlignment = NSTextAlignmentCenter;
    self.message.numberOfLines = 3;
    self.message.layer.cornerRadius = 8;
    self.message.clipsToBounds = YES;
    self.message.alpha = 0;
    [self.view addSubview:self.message];
    if (PLSettings.look == PLLookClassic) self.tab = MenuTab;
    [self makeLook];

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(makeLook) name:PLLookDidChange object:nil];
    [center addObserver:self selector:@selector(storeDidChange) name:PLStoreDidChange object:nil];
    [center addObserver:self selector:@selector(pageDidChange:) name:PLPageDidChange object:nil];
    [center addObserver:self selector:@selector(playerDidChange) name:PLPlayerDidChange object:nil];
    [center addObserver:self selector:@selector(playerDidMove) name:PLPlayerDidMove object:nil];
    [center addObserver:self selector:@selector(playerDidSkip) name:PLPlayerDidSkip object:nil];
}

- (UIViewController *)childViewControllerForStatusBarStyle {
    return self.look;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.look.view.frame = self.view.bounds;
}

#pragma mark - The look

- (void)makeLook {
    [self closeSheet];
    [self.look keepPlace];
    [self.look willMoveToParentViewController:nil];
    [self.look.view removeFromSuperview];
    [self.look removeFromParentViewController];

    BOOL isLight = PLSettings.isLight;
    PLPalette *palette = nil;
    switch (PLSettings.look) {
        case PLLookTape:
            palette = [PLPalette tape:isLight];
            self.look = [[PLTapeLook alloc] initWithHost:self palette:palette];
            break;
        case PLLookWheel:
            palette = [PLPalette wheel:isLight];
            self.look = [[PLWheelLook alloc] initWithHost:self palette:palette];
            break;
        case PLLookClassic:
            palette = [PLPalette classic:isLight];
            self.look = [[PLClassicLook alloc] initWithHost:self palette:palette];
            break;
    }
    // Only Classic can show the menu.
    if (self.isAtMenu && PLSettings.look != PLLookClassic) self.tab = 0;
    [self addChildViewController:self.look];
    self.look.view.frame = self.view.bounds;
    [self.view insertSubview:self.look.view belowSubview:self.message];
    [self.look didMoveToParentViewController:self];
    [self.look.view layoutIfNeeded];
    // The settings page shows what was chosen.
    [self reloadPage];
    [self.look showPageFrom:0];
    [self.look playerDidChange];
    [self.look lyricsDidChange];
    [self.look showScreenAnimated:NO];

    self.message.backgroundColor = palette.accent;
    self.message.textColor = palette.accentInk;
    self.message.font = [palette fontOfSize:PLSettings.look == PLLookTape ? 18 : 15 weight:PLWeightSemiBold];
    self.view.window.backgroundColor = palette.background;
    [self setNeedsStatusBarAppearanceUpdate];
}

#pragma mark - Pages

- (PLPage *)page {
    return self.stacks[(NSUInteger)self.tab].lastObject;
}

- (BOOL)canGoBack {
    return self.stacks[(NSUInteger)self.tab].count > 1;
}

- (void)reloadPage {
    PLPage *page = self.page;
    if (page.reload) page.reload(page);
}

- (void)selectTab:(NSInteger)tab {
    [self closeSheet];
    NSMutableArray *stack = self.stacks[(NSUInteger)tab];
    // The present tab again: back to its first page.
    if (tab == self.tab && stack.count > 1) [stack removeObjectsInRange:NSMakeRange(1, stack.count - 1)];
    self.tab = tab;
    [self reloadPage];
    [self.look showPageFrom:0];
}

- (BOOL)isAtMenu {
    return self.tab == MenuTab;
}

- (void)openMenu {
    self.tab = MenuTab;
    [self reloadPage];
    [self.look showPageFrom:-1];
}

- (void)openTab:(NSInteger)tab filter:(NSInteger)filter {
    [self.look keepPlace];
    NSMutableArray<PLPage *> *stack = self.stacks[(NSUInteger)tab];
    if (stack.count > 1) [stack removeObjectsInRange:NSMakeRange(1, stack.count - 1)];
    self.tab = tab;
    PLPage *page = self.page;
    if (filter >= 0 && filter != page.filter) {
        page.changeFilter(filter);
    } else {
        [self reloadPage];
    }
    [self.look showPageFrom:1];
}

- (void)openPlayer {
    self.screen = PLScreenNowPlaying;
}

- (void)push:(PLPage *)page {
    if (page.isOptions && self.look.showsSheets) {
        [self.sheets addObject:page];
        return [self.look showSheet:page];
    }
    // From the options to an album, for example.
    [self closeSheet];
    self.screen = PLScreenPage;
    [self.look keepPlace];
    [self.stacks[(NSUInteger)self.tab] addObject:page];
    [self.look showPageFrom:1];
}

- (void)closeSheet {
    if (!self.sheets.count) return;
    [self.sheets removeAllObjects];
    [self.look showSheet:nil];
}

- (void)pop {
    if (self.sheets.count) {
        [self.sheets removeLastObject];
        return [self.look showSheet:self.sheets.lastObject];
    }
    if (self.canGoBack) [self goBack];
}

- (void)goBack {
    if (!self.canGoBack) return;
    [self.stacks[(NSUInteger)self.tab] removeLastObject];
    [self reloadPage];
    [self.look showPageFrom:-1];
}

- (PLPage *)upNextPage {
    if (!_upNext) _upNext = [self.pages queuePage];
    _upNext.reload(_upNext);
    return _upNext;
}

- (void)openQueue {
    self.screen = PLScreenPage;
    if (![self.page.title isEqualToString:@"Up next"]) [self push:[self.pages queuePage]];
}

- (void)pageDidChange:(NSNotification *)notification {
    if (notification.object == self.page) [self.look pageDidChange];
}

/// Many changes can come at once, such as when songs are saved. One look at them is enough.
- (void)storeDidChange {
    if (self.needsReload) return;
    self.needsReload = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        self.needsReload = NO;
        [self reloadPage];
        [self.look pageDidChange];
        [self.look playerDidChange];
    });
}

#pragma mark - The player

- (void)setScreen:(PLScreen)screen {
    if (screen != PLScreenPage && ![PLPlayer shared].song) return;
    if (_screen == screen) return;
    _screen = screen;
    if (screen == PLScreenLyrics) [self loadLyrics];
    [self.look showScreenAnimated:YES];
}

- (void)playerDidChange {
    if (![PLPlayer shared].song) self.screen = PLScreenPage;
    if (self.screen == PLScreenLyrics) [self loadLyrics];
    if (self.page.followsPlayer) {
        [self reloadPage];
        [self.look pageDidChange];
    }
    [self.look playerDidChange];
}

- (void)playerDidMove {
    if ([UIApplication sharedApplication].applicationState != UIApplicationStateBackground) [self.look playerDidMove];
}

- (void)playerDidSkip {
    [self say:[PLPlayer shared].problem];
}

- (BOOL)isFavourite {
    return [[PLStore shared].library isSong:[PLPlayer shared].song inList:PLListFavourites];
}

- (void)toggleFavourite {
    PLStore *store = [PLStore shared];
    [store.library setSong:[PLPlayer shared].song inList:PLListFavourites to:!self.isFavourite];
    [store changed];
}

/// Only when the user can see them, so that LRCLib is not asked for songs nobody reads along.
- (void)loadLyrics {
    PLSong *song = [PLPlayer shared].song;
    if (!song || [song isEqual:self.lyricsSong]) return;
    self.lyricsSong = song;
    self.lyrics = @[];
    self.lyricsNote = @"Looking for the lyrics…";
    [self.look lyricsDidChange];
#if !PL_DEMO
    PLLoadLyrics(song, ^(NSArray *lines, NSString *problem) {
        if (self.lyricsSong != song) return;
        self.lyrics = lines;
        self.lyricsNote = problem;
        [self.look lyricsDidChange];
    });
#endif
}

#if PL_DEMO
- (void)showLyrics:(NSArray *)lyrics {
    self.lyricsSong = [PLPlayer shared].song;
    self.lyrics = lyrics;
    [self.look lyricsDidChange];
}
#endif

#pragma mark - Messages and questions

- (void)say:(NSString *)text {
    if (!text.length) return;
    CGFloat width = self.view.bounds.size.width - 40;
    self.message.text = text;
    CGSize size = [self.message sizeThatFits:CGSizeMake(width - 24, 200)];
    self.message.frame = CGRectMake(20, self.look.topInset + 6, width, MIN(size.height, 90) + 18);
    self.message.alpha = 1;
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, text);
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hideMessage) object:nil];
    [self performSelector:@selector(hideMessage) withObject:nil afterDelay:MAX(1.5, text.length * 0.06)];
}

- (void)hideMessage {
    [UIView animateWithDuration:0.2 animations:^{ self.message.alpha = 0; }];
}

- (void)askForText:(NSString *)title text:(NSString *)text placeholder:(NSString *)placeholder done:(void (^)(NSString *))done {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = text;
        field.placeholder = placeholder;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
               done(weakAlert.textFields.firstObject.text ?: @"");
           }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)confirm:(NSString *)title button:(NSString *)button done:(void (^)(void))done {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:button style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) { done(); }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)shareFile:(NSURL *)file {
    UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[ file ] applicationActivities:nil];
    [self presentViewController:sheet animated:YES completion:nil];
}

@end
