#import "PLClassicLook.h"

#import "PLPictures.h"
#import "PLPlayer.h"
#import "PLSong.h"
#import "PLStore.h"
#import "PLText.h"
#import "PLWheelLookSubclass.h"

static const CGFloat BarHeight = 24, MenuRow = 28;

@interface PLClassicLook ()
@property (nonatomic, strong) UIView *body;
@property (nonatomic, strong) UIView *bar;
@property (nonatomic, strong) CAGradientLayer *barShine;
@property (nonatomic, strong) UIButton *barTitle;
@property (nonatomic, strong) UIButton *barShuffle;
@property (nonatomic, strong) UIImageView *barState;
@property (nonatomic, strong) PLBatteryView *battery;
/// A cover beside the menu, larger than its frame and slowly moving.
@property (nonatomic, strong) UIView *preview;
@property (nonatomic, strong) UIImageView *previewCover;
@property (nonatomic, strong) CAGradientLayer *previewShade;
@property (nonatomic, strong) PLSong *previewSong;
@end

@implementation PLClassicLook

- (void)viewDidLoad {
    [super viewDidLoad];
    PLPalette *palette = self.palette;
    self.body = [[UIView alloc] init];
    self.body.backgroundColor = palette.hub;
    self.body.layer.cornerRadius = 26;
    [self.view insertSubview:self.body atIndex:0];
    self.display.layer.borderWidth = 3;
    self.display.layer.cornerRadius = 7;

    self.bar = [[UIView alloc] init];
    [self.display addSubview:self.bar];
    self.barShine = [CAGradientLayer layer];
    NSArray<UIColor *> *shine = palette.isLight ? @[ PLHex(0xfafafb), PLHex(0xd3d5d9) ] : @[ PLHex(0x2b2b2e), PLHex(0x48484d) ];
    self.barShine.colors = @[ (id)shine[0].CGColor, (id)shine[1].CGColor ];
    [self.bar.layer addSublayer:self.barShine];
    // Touching the title goes back, for those who do not use the wheel.
    self.barTitle = [UIButton buttonWithType:UIButtonTypeCustom];
    self.barTitle.titleLabel.font = [palette fontOfSize:13 weight:PLWeightSemiBold];
    self.barTitle.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.barTitle.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [self.barTitle setTitleColor:palette.ink forState:UIControlStateNormal];
    [self.barTitle addTarget:self action:@selector(titleWasPressed) forControlEvents:UIControlEventTouchUpInside];
    [self.bar addSubview:self.barTitle];
    self.barShuffle = PLIconButton(@"shuffle", 15, @"Shuffle", self, @selector(shuffle));
    self.barShuffle.tintColor = palette.ink;
    [self.bar addSubview:self.barShuffle];
    self.barState = [[UIImageView alloc] init];
    self.barState.tintColor = palette.accent;
    [self.bar addSubview:self.barState];
    self.battery = [[PLBatteryView alloc] init];
    self.battery.tintColor = palette.ink;
    [self.bar addSubview:self.battery];

    self.preview = [[UIView alloc] init];
    self.preview.clipsToBounds = YES;
    self.preview.userInteractionEnabled = NO;
    [self.list addSubview:self.preview];
    self.previewCover = [[UIImageView alloc] init];
    self.previewCover.contentMode = UIViewContentModeScaleAspectFill;
    self.previewCover.clipsToBounds = YES;
    [self.preview addSubview:self.previewCover];
    self.previewShade = [CAGradientLayer layer];
    self.previewShade.startPoint = CGPointMake(0, 0.5);
    self.previewShade.endPoint = CGPointMake(1, 0.5);
    self.previewShade.colors = @[ (id)[UIColor colorWithWhite:0 alpha:0.45].CGColor, (id)[UIColor colorWithWhite:0 alpha:0].CGColor ];
    [self.preview.layer addSublayer:self.previewShade];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(movePreview) name:UIApplicationWillEnterForegroundNotification object:nil];
}

- (BOOL)showsIcons {
    return NO;
}

- (void)placeParts {
    CGSize size = self.view.bounds.size;
    CGFloat bodyWidth = size.width - 12, wheel = round(bodyWidth * 0.665);
    // On taller phones the player stays as it was, with space around it.
    CGFloat space = size.height - self.topInset - self.bottomInset - 8;
    CGFloat height = MIN(space, bodyWidth * 1.78), top = self.topInset + 2 + (space - height) / 2;
    self.body.frame = CGRectMake(6, top, bodyWidth, height);
    CGFloat displayHeight = round(height - wheel - 18 - 24 - 24);
    self.display.frame = CGRectMake(6 + 14, top + 14, bodyWidth - 28, displayHeight);
    CGFloat below = CGRectGetMaxY(self.display.frame), rest = CGRectGetMaxY(self.body.frame) - below;
    self.wheel.frame = CGRectMake((size.width - wheel) / 2, below + round((rest - wheel) / 2), wheel, wheel);
}

- (CGRect)contentRect {
    CGRect inside = CGRectInset(self.display.bounds, 3, 3);
    return CGRectMake(3, 3 + BarHeight, inside.size.width, inside.size.height - BarHeight);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = [self contentRect].size.width;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.bar.frame = CGRectMake(3, 3, width, BarHeight);
    self.barShine.frame = self.bar.bounds;
    [CATransaction commit];
    self.battery.frame = CGRectMake(width - 32, 7, 26, 11);
    self.barState.frame = CGRectMake(width - 52, 6, 12, 12);
    self.barShuffle.frame = CGRectMake(width - 96, 0, 40, BarHeight);
    self.barTitle.frame = CGRectMake(9, 0, width - 9 - (self.barShuffle.hidden ? 60 : 100), BarHeight);
}

- (void)layoutPage {
    for (UIView *view in @[ self.tabs, self.header, self.headerLine, self.strip ]) view.hidden = YES;
    PLPage *page = self.host.page;
    CGFloat width = self.list.bounds.size.width, height = self.list.bounds.size.height, y = 0;
    BOOL isSearch = page.kind == PLPageSearch, isMenu = self.host.isAtMenu && !self.host.canGoBack;
    self.searchBox.hidden = !isSearch;
    if (isSearch) {
        self.searchBox.frame = CGRectMake(8, 6, width - 16, 36);
        self.searchField.frame = CGRectMake(38, 0, width - 16 - 44, 36);
        y = 44;
    }
    // The menu leads to songs, albums and artists.
    self.filters.hidden = !isSearch;
    if (isSearch) {
        self.filters.frame = CGRectMake(0, y + 4, width, 28);
        y += 38;
    }
    self.preview.hidden = !isMenu;
    CGFloat tableWidth = isMenu ? round(width * 0.54) : width;
    self.table.frame = CGRectMake(0, y, tableWidth, height - y);
    [self placeCovers];
    if (!isMenu) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.preview.frame = CGRectMake(tableWidth, 0, width - tableWidth, height);
    self.previewShade.frame = CGRectMake(0, 0, (width - tableWidth) / 2, height);
    self.previewCover.bounds = CGRectMake(0, 0, height * 1.1, height * 1.1);
    self.previewCover.center = CGPointMake((width - tableWidth) / 2, height / 2);
    [CATransaction commit];
    [self movePreview];
}

/// From one side of the cover to the other and back.
- (void)movePreview {
    if (self.preview.hidden || UIAccessibilityIsReduceMotionEnabled() || [self.previewCover.layer animationForKey:@"move"]) return;
    CGFloat reach = (self.previewCover.bounds.size.width - self.preview.bounds.size.width) / 2 - 2;
    if (reach <= 0) return;
    CABasicAnimation *move = [CABasicAnimation animationWithKeyPath:@"position.x"];
    move.fromValue = @(self.preview.bounds.size.width / 2 + reach);
    move.toValue = @(self.preview.bounds.size.width / 2 - reach);
    move.duration = 14;
    move.autoreverses = YES;
    move.repeatCount = HUGE_VALF;
    move.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [self.previewCover.layer addAnimation:move forKey:@"move"];
}

- (void)showBars {
    [super showBars];
    [self showTitle];
    [self choosePreview];
}

- (void)showTitle {
    PLPage *page = self.host.page;
    PLScreen screen = self.host.screen;
    NSString *title = screen == PLScreenNowPlaying ? @"Now Playing" : screen == PLScreenLyrics ? @"Lyrics" : page.title;
    // Albums and artists are the songs' page with a filter.
    if (screen == PLScreenPage && page.filters && page.kind != PLPageSearch) title = page.filters[(NSUInteger)page.filter];
    [self.barTitle setTitle:title forState:UIControlStateNormal];
    BOOL canShuffle = screen == PLScreenPage && page.shuffle;
    if (self.barShuffle.hidden == canShuffle) {
        self.barShuffle.hidden = !canShuffle;
        [self.view setNeedsLayout];
    }
}

/// The song that plays, or else any from this phone.
- (void)choosePreview {
    PLSong *song = [PLPlayer shared].song;
    NSArray<PLSong *> *songs = [PLStore shared].phoneSongs;
    if (!song) song = [songs containsObject:self.previewSong] ? self.previewSong : songs.count ? songs[arc4random_uniform((uint32_t)songs.count)] : nil;
    if (self.previewCover.image && (song == self.previewSong || [song isEqual:self.previewSong])) return;
    self.previewSong = song;
    self.previewCover.image = PLSunset(PLNumberOfName(song.album ?: song.title), 240);
    __weak typeof(self) weakSelf = self;
    PLLoadCover(song, 240, ^(UIImage *image) {
        if (image && weakSelf.previewSong == song) weakSelf.previewCover.image = image;
    });
}

- (void)playerDidChange {
    [super playerDidChange];
    PLPlayer *player = [PLPlayer shared];
    self.barState.image = player.song ? PLIcon(player.isPlaying ? @"play" : @"pause", 12) : nil;
    [self choosePreview];
}

- (void)showScreenAnimated:(BOOL)animated {
    [super showScreenAnimated:animated];
    [self showTitle];
}

- (CGFloat)heightOfRow:(PLRow *)row {
    if (row.kind == PLRowNote) return [super heightOfRow:row];
    // With a cover.
    if (row.kind == PLRowSong || row.kind == PLRowList) return 46;
    return self.host.isAtMenu ? MenuRow : 34;
}

- (void)titleWasPressed {
    self.wheel.onPress(PLWheelMenu);
}

- (void)leaveTab {
    if (!self.host.isAtMenu) [self.host openMenu];
}

@end
