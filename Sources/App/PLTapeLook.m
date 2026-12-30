#import "PLTapeLook.h"

#import "PLPictures.h"
#import "PLPlayer.h"
#import "PLSong.h"
#import "PLTapeParts.h"
#import "PLText.h"

static const CGFloat TabsHeight = 54, MiniHeight = 52, KeysHeight = 46;

#pragma mark - The look

@interface PLTapeLook () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIView *bar;
@property (nonatomic, strong) UILabel *barTitle;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *barShuffle;
@property (nonatomic, strong) UIView *searchBox;
@property (nonatomic, strong) PLFilterBar *filters;
@property (nonatomic, strong) UIControl *mini;
@property (nonatomic, strong) UIView *miniStripe;
@property (nonatomic, strong) UIImageView *miniCover;
@property (nonatomic, strong) UILabel *miniTitle;
@property (nonatomic, strong) UILabel *miniArtist;
@property (nonatomic, strong) UIButton *miniPlay;
@property (nonatomic, strong) UIButton *miniNext;
@property (nonatomic, strong) UIView *tabs;
@property (nonatomic, copy) NSArray<UIButton *> *tabButtons;
@property (nonatomic, strong) PLCassette *headerCassette;

@property (nonatomic, strong) UIView *playing;
@property (nonatomic, strong) UILabel *playingFrom;
@property (nonatomic, strong) PLCassette *cassette;
@property (nonatomic, strong) UILabel *songTitle;
@property (nonatomic, strong) UILabel *songArtist;
@property (nonatomic, strong) PLSeekBar *seekBar;
@property (nonatomic, strong) UIButton *lyricsButton;
@property (nonatomic, strong) UIButton *heartButton;
@property (nonatomic, strong) UIButton *upNextButton;
@property (nonatomic, strong) PLUpNextList *upNext;
/// The next songs have most of the screen, and the cover is small.
@property (nonatomic) BOOL isExpanded;
/// Beside the small cover, in place of the keys, and a line for the seek bar.
@property (nonatomic, strong) UIButton *smallPlay;
@property (nonatomic, strong) UIButton *smallNext;
@property (nonatomic, strong) UIView *smallLine;
@property (nonatomic, strong) PLTapeSheet *sheet;
/// The album's cover, in place of the cassette. Without an image if the song has none.
@property (nonatomic, strong) UIImageView *cover;
@property (nonatomic, strong) PLSong *coverSong;
@property (nonatomic, strong) PLPianoKeys *keys;

@property (nonatomic, strong) UIView *words;
@property (nonatomic, strong) UIView *wordsHeader;
@property (nonatomic, strong) UIView *wordsStripe;
@property (nonatomic, strong) UILabel *wordsTitle;
@property (nonatomic, strong) UILabel *wordsArtist;
@property (nonatomic, strong) UIButton *wordsClose;
@property (nonatomic, strong) PLLyricsView *lyricsView;
@property (nonatomic, strong) PLPianoKeys *wordsKeys;
@end

@implementation PLTapeLook

- (void)viewDidLoad {
    [super viewDidLoad];
    [self makePage];
    [self makePlaying];
    [self makeWords];
    self.sheet = [[PLTapeSheet alloc] initWithLook:self];
    [self.view addSubview:self.sheet];
}

- (UILabel *)labelIn:(UIView *)view font:(UIFont *)font color:(UIColor *)color {
    UILabel *label = PLLabel(font, color);
    [view addSubview:label];
    return label;
}

- (UIButton *)textButton:(NSString *)title icon:(NSString *)icon action:(SEL)action in:(UIView *)view {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.titleLabel.font = PLTapeFont(17, PLWeightSemiBold);
    button.tintColor = self.palette.ink;
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:self.palette.ink forState:UIControlStateNormal];
    [button setImage:PLIcon(icon, 20) forState:UIControlStateNormal];
    button.imageEdgeInsets = UIEdgeInsetsMake(0, -4, 0, 4);
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [view addSubview:button];
    return button;
}

- (void)makePage {
    PLPalette *palette = self.palette;
    UIView *view = self.view;
    self.bar = [[UIView alloc] init];
    [view addSubview:self.bar];
    self.barTitle = [self labelIn:self.bar font:nil color:palette.ink];
    self.barTitle.adjustsFontSizeToFitWidth = YES;
    self.barTitle.minimumScaleFactor = 0.6;
    self.backButton = PLIconButton(@"back", 24, @"Back", self.host, @selector(goBack));
    self.backButton.tintColor = palette.ink;
    [self.bar addSubview:self.backButton];
    self.barShuffle = PLIconButton(@"shuffle", 24, @"Shuffle all songs", self, @selector(shuffle));
    self.barShuffle.tintColor = palette.accent;
    [self.bar addSubview:self.barShuffle];

    self.searchBox = [[UIView alloc] init];
    self.searchBox.backgroundColor = PLHex(0xfffdf6);
    self.searchBox.layer.cornerRadius = 4;
    UIImageView *lens = [[UIImageView alloc] initWithImage:PLIcon(@"search", 20)];
    lens.tintColor = PLHex(0x2b2540);
    lens.frame = CGRectMake(12, 13, 20, 20);
    [self.searchBox addSubview:lens];
    self.searchField.font = PLHandFont(22);
    self.searchField.textColor = self.searchField.tintColor = PLHex(0x2b2540);
    self.searchField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"Song, artist or link" attributes:@{ NSForegroundColorAttributeName : PLHex(0x6d6880) }];
    [self.searchBox addSubview:self.searchField];
    [self.bar addSubview:self.searchBox];

    self.filters = [[PLFilterBar alloc] init];
    self.filters.contentInset = UIEdgeInsetsMake(0, 16, 0, 16);
    [view addSubview:self.filters];
    [view addSubview:self.table];
    self.table.contentInset = UIEdgeInsetsMake(2, 0, 8, 0);

    self.mini = [[UIControl alloc] init];
    self.mini.layer.cornerRadius = 6;
    self.mini.clipsToBounds = YES;
    self.mini.accessibilityLabel = @"Now playing";
    [self.mini addTarget:self action:@selector(openPlaying) forControlEvents:UIControlEventTouchUpInside];
    self.miniStripe = [[UIView alloc] init];
    self.miniStripe.userInteractionEnabled = NO;
    [self.mini addSubview:self.miniStripe];
    self.miniCover = [[UIImageView alloc] init];
    self.miniCover.contentMode = UIViewContentModeScaleAspectFill;
    self.miniCover.clipsToBounds = YES;
    [self.mini addSubview:self.miniCover];
    self.miniTitle = [self labelIn:self.mini font:PLTapeFont(18, PLWeightBold) color:nil];
    self.miniArtist = [self labelIn:self.mini font:PLTapeFont(14, PLWeightSemiBold) color:nil];
    self.miniPlay = PLIconButton(@"pause", 22, @"Pause", [PLPlayer shared], @selector(toggle));
    self.miniNext = PLIconButton(@"next", 22, @"Next", [PLPlayer shared], @selector(next));
    [self.mini addSubview:self.miniPlay];
    [self.mini addSubview:self.miniNext];
    [view addSubview:self.mini];

    self.tabs = [[UIView alloc] init];
    self.tabs.backgroundColor = palette.background;
    [view addSubview:self.tabs];
    NSMutableArray *buttons = [NSMutableArray array];
    for (NSInteger i = 0; i < 4; i++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = i;
        button.accessibilityLabel = PLTabNames[i];
        [button addTarget:self action:@selector(tabWasPicked:) forControlEvents:UIControlEventTouchUpInside];
        UIImageView *icon = [[UIImageView alloc] initWithImage:PLIcon(PLTabIcons[i], 22)];
        icon.tag = 101;
        [button addSubview:icon];
        UILabel *label = [self labelIn:button font:PLTapeFont(13, PLWeightSemiBold) color:palette.dim];
        label.text = PLTabNames[i];
        label.textAlignment = NSTextAlignmentCenter;
        label.tag = 102;
        [self.tabs addSubview:button];
        [buttons addObject:button];
    }
    self.tabButtons = buttons;
}

- (void)makePlaying {
    PLPalette *palette = self.palette;
    UIView *view = self.playing = [[UIView alloc] init];
    view.backgroundColor = palette.background;
    view.hidden = YES;
    [self.view addSubview:view];
    UIButton *close = PLIconButton(@"down", 24, @"Close", self, @selector(closePlaying));
    close.tintColor = palette.ink;
    close.tag = 101;
    [view addSubview:close];
    self.playingFrom = [self labelIn:view font:PLTapeFont(17, PLWeightSemiBold) color:palette.ink];
    self.playingFrom.textAlignment = NSTextAlignmentCenter;
    self.cassette = [[PLCassette alloc] init];
    self.cassette.side = @"A";
    [view addSubview:self.cassette];
    self.cover = [[UIImageView alloc] init];
    self.cover.contentMode = UIViewContentModeScaleAspectFill;
    self.cover.clipsToBounds = YES;
    self.cover.layer.cornerRadius = 6;
    [view addSubview:self.cover];
    self.songTitle = [self labelIn:view font:PLTapeFont(25, PLWeightBold) color:palette.ink];
    self.songTitle.adjustsFontSizeToFitWidth = YES;
    self.songTitle.minimumScaleFactor = 0.65;
    self.songArtist = [self labelIn:view font:PLTapeFont(18, PLWeightMedium) color:palette.dim];
    self.seekBar = [[PLSeekBar alloc] initWithPalette:palette font:PLTapeFont(14, PLWeightMedium)];
    [view addSubview:self.seekBar];
    self.upNextButton = [self textButton:@"Up next" icon:@"up" action:@selector(toggleUpNext) in:view];
    self.upNextButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    self.lyricsButton = PLIconButton(@"lyrics", 22, @"Lyrics", self, @selector(openWords));
    self.lyricsButton.tintColor = palette.ink;
    [view addSubview:self.lyricsButton];
    self.heartButton = PLIconButton(@"heart", 22, @"Favourite", self, @selector(heartWasPressed));
    [view addSubview:self.heartButton];
    self.upNext = [[PLUpNextList alloc] initWithLook:self];
    __weak typeof(self) weakSelf = self;
    self.upNext.onExpand = ^(BOOL expand) { [weakSelf expandUpNext:expand]; };
    [view addSubview:self.upNext];
    self.keys = [[PLPianoKeys alloc] initWithPalette:palette];
    [view addSubview:self.keys];
    self.smallPlay = PLIconButton(@"pause", 24, @"Pause", [PLPlayer shared], @selector(toggle));
    self.smallNext = PLIconButton(@"next", 24, @"Next", [PLPlayer shared], @selector(next));
    self.smallPlay.tintColor = palette.accent;
    self.smallNext.tintColor = palette.ink;
    self.smallLine = [[UIView alloc] init];
    self.smallLine.backgroundColor = palette.accent;
    for (UIView *part in @[ self.smallPlay, self.smallNext, self.smallLine ]) [view addSubview:part];
    // The small picture is also the way back to the large one.
    self.cover.userInteractionEnabled = YES;
    [self.cover addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(shrinkUpNext)]];
    UIPanGestureRecognizer *pull = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(playingWasPulled:)];
    pull.delegate = self;
    [view addGestureRecognizer:pull];
}

- (void)makeWords {
    PLPalette *palette = self.palette;
    UIView *view = self.words = [[UIView alloc] init];
    view.backgroundColor = palette.background;
    view.hidden = YES;
    [self.view addSubview:view];
    self.wordsHeader = [[UIView alloc] init];
    [view addSubview:self.wordsHeader];
    self.wordsTitle = [self labelIn:self.wordsHeader font:PLTapeFont(22, PLWeightBold) color:nil];
    self.wordsArtist = [self labelIn:self.wordsHeader font:PLTapeFont(15, PLWeightSemiBold) color:nil];
    self.wordsClose = PLIconButton(@"down", 24, @"Close lyrics", self, @selector(openPlaying));
    [self.wordsHeader addSubview:self.wordsClose];
    self.wordsStripe = [[UIView alloc] init];
    [view addSubview:self.wordsStripe];
    self.lyricsView = [[PLLyricsView alloc] initWithPalette:palette onPaper:YES];
    [view addSubview:self.lyricsView];
    self.wordsKeys = [[PLPianoKeys alloc] initWithPalette:palette];
    [view addSubview:self.wordsKeys];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGSize size = self.view.bounds.size;
    CGFloat statusBar = self.topInset, home = self.bottomInset;
    self.tabs.frame = CGRectMake(0, size.height - TabsHeight - home, size.width, TabsHeight + home);
    CGFloat tab = size.width / 4;
    for (UIButton *button in self.tabButtons) {
        button.frame = CGRectMake(button.tag * tab, 0, tab, TabsHeight);
        [button viewWithTag:101].frame = CGRectMake((tab - 22) / 2, 7, 22, 22);
        [button viewWithTag:102].frame = CGRectMake(0, 31, tab, 17);
    }
    self.mini.frame = CGRectMake(10, size.height - home - TabsHeight - MiniHeight - 6, size.width - 20, MiniHeight);
    self.miniStripe.frame = CGRectMake(0, 0, 10, MiniHeight);
    self.miniCover.frame = CGRectMake(0, 0, MiniHeight, MiniHeight);
    CGFloat miniText = self.miniCover.image ? MiniHeight + 10 : 20;
    self.miniTitle.frame = CGRectMake(miniText, 6, size.width - 20 - miniText - 94, 21);
    self.miniArtist.frame = CGRectMake(miniText, 28, size.width - 20 - miniText - 94, 17);
    self.miniPlay.frame = CGRectMake(size.width - 20 - 90, 4, 44, 44);
    self.miniNext.frame = CGRectMake(size.width - 20 - 46, 4, 44, 44);
    [self layoutPage];

    // Not their frames: these views may be on their way in or out, moved by a transform.
    for (UIView *view in @[ self.playing, self.words, self.sheet ]) {
        view.bounds = self.view.bounds;
        view.center = CGPointMake(size.width / 2, size.height / 2);
    }
    [self layoutPlaying];

    self.wordsHeader.frame = CGRectMake(12, statusBar + 2, size.width - 24, 58);
    self.wordsTitle.frame = CGRectMake(16, 6, size.width - 24 - 16 - 50, 27);
    self.wordsArtist.frame = CGRectMake(16, 33, size.width - 24 - 16 - 50, 19);
    self.wordsClose.frame = CGRectMake(size.width - 24 - 48, 7, 44, 44);
    self.wordsStripe.frame = CGRectMake(12, statusBar + 60, size.width - 24, 9);
    CGFloat top = statusBar + 69;
    self.lyricsView.frame = CGRectMake(12, top, size.width - 24, size.height - home - top - KeysHeight - 20);
    self.wordsKeys.frame = CGRectMake(0, size.height - home - KeysHeight - 10, size.width, KeysHeight);
}

/// From top to bottom: the cover or cassette, the song, the seek bar with the keys, and what comes next. Expanded, the song
/// is beside a small cover, and the list has the rest.
- (void)layoutPlaying {
    CGSize size = self.view.bounds.size;
    CGFloat statusBar = self.topInset, bottom = size.height, home = self.bottomInset;
    [self.playing viewWithTag:101].frame = CGRectMake(8, statusBar, 44, 44);
    self.playingFrom.frame = CGRectMake(56, statusBar, size.width - 112, 44);

    static const CGFloat texts = 54, seekBar = 42, row = 40, small = 54;
    CGFloat y = statusBar + 44, full = size.width;
    BOOL hasCover = self.cover.image != nil;
    // The large picture leaves room for more than three of the next songs.
    CGFloat space = bottom - home - y - 6 - texts - seekBar - KeysHeight - row - 3.4 * PLUpNextRow;
    CGFloat large = MIN(space, hasCover ? full - 48 : round((full - 24) * 0.64));
    CGFloat height = self.isExpanded ? small : large, width = hasCover ? height : round(height / 0.64);
    CGPoint middle = CGPointMake(self.isExpanded ? 16 + width / 2 : full / 2, y + height / 2);
    self.cover.bounds = CGRectMake(0, 0, width, height);
    self.cover.center = middle;
    // The cassette keeps its size and is scaled, because its reels cannot follow a changing one.
    self.cassette.bounds = CGRectMake(0, 0, round(large / 0.64), large);
    self.cassette.center = middle;
    self.cassette.transform = CGAffineTransformMakeScale(height / large, height / large);
    self.cover.hidden = !hasCover;
    self.cassette.hidden = hasCover;

    CGFloat x = self.isExpanded ? 16 + width + 12 : 16, textTop = self.isExpanded ? y + 1 : y + height + 6;
    self.songTitle.frame = CGRectMake(x, textTop, full - x - 104, 30);
    self.songArtist.frame = CGRectMake(x, textTop + 29, full - x - 104, 22);
    self.lyricsButton.frame = CGRectMake(full - 98, textTop + 4, 44, 44);
    self.heartButton.frame = CGRectMake(full - 54, textTop + 4, 44, 44);
    self.smallPlay.frame = self.lyricsButton.frame;
    self.smallNext.frame = self.heartButton.frame;
    // The seek bar and the keys fold into the line under the small cover, and out of it.
    CGFloat fold = y + small + 6;
    if (!self.isExpanded) y = textTop + texts;
    self.seekBar.frame = CGRectMake(16, self.isExpanded ? fold - 20 : y, full - 32, seekBar);
    y += seekBar;
    self.keys.frame = CGRectMake(0, self.isExpanded ? fold - 24 : y, full, KeysHeight);
    y = self.isExpanded ? fold + 4 : y + KeysHeight;
    for (UIView *part in @[ self.seekBar, self.keys, self.lyricsButton, self.heartButton ]) part.alpha = self.isExpanded ? 0 : 1;
    for (UIView *part in @[ self.smallPlay, self.smallNext, self.smallLine ]) part.alpha = self.isExpanded ? 1 : 0;
    [self layoutLineAt:fold];
    self.upNextButton.frame = CGRectMake(20, y, full - 40, row);
    y += row;
    self.upNext.frame = CGRectMake(0, y, full, bottom - y);
    self.upNext.contentInset = UIEdgeInsetsMake(0, 0, home, 0);
}

/// How far the song is, as wide as the part that has played.
- (void)layoutLineAt:(CGFloat)y {
    PLPlayer *player = [PLPlayer shared];
    double part = player.duration > 0 ? MIN(player.position / player.duration, 1) : 0;
    self.smallLine.frame = CGRectMake(16, y, (self.view.bounds.size.width - 32) * part, 3);
}

- (void)shrinkUpNext {
    [self expandUpNext:NO];
}

- (void)toggleUpNext {
    [self expandUpNext:!self.isExpanded];
}

- (void)setIsExpandedNow:(BOOL)expand {
    self.isExpanded = expand;
    self.upNextButton.accessibilityLabel = expand ? @"Up next, show less" : @"Up next, show more";
    self.upNextButton.imageView.transform = expand ? CGAffineTransformMakeRotation(M_PI) : CGAffineTransformIdentity;
    [self layoutPlaying];
}

/// Everything glides to its new place on the same screen.
- (void)expandUpNext:(BOOL)expand {
    if (self.isExpanded == expand) return;
    if (UIAccessibilityIsReduceMotionEnabled()) return [self setIsExpandedNow:expand];
    [UIView animateWithDuration:0.45
                          delay:0
         usingSpringWithDamping:0.88
          initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ [self setIsExpandedNow:expand]; }
                     completion:nil];
}

/// Looks for the cover of the song, and shows the cassette until it is found.
- (void)showCover {
    PLSong *song = [PLPlayer shared].song;
    if ([song isEqual:self.coverSong] && (self.cover.image || !song)) return;
    BOOL isOther = ![song isEqual:self.coverSong];
    self.coverSong = song;
    if (isOther) self.cover.image = self.miniCover.image = nil;
    __weak typeof(self) weakSelf = self;
    PLLoadCover(song, MiniHeight, ^(UIImage *image) {
        if (!image || ![song isEqual:weakSelf.coverSong]) return;
        weakSelf.miniCover.image = image;
        [weakSelf.view setNeedsLayout];
    });
    PLLoadCover(song, self.view.bounds.size.width - 48, ^(UIImage *image) {
        if (!image || ![song isEqual:weakSelf.coverSong]) return;
        weakSelf.cover.image = image;
        [weakSelf.view setNeedsLayout];
    });
    [self.view setNeedsLayout];
}

- (void)layoutPage {
    CGSize size = self.view.bounds.size;
    CGFloat statusBar = self.topInset, home = self.bottomInset;
    PLPage *page = self.host.page;
    BOOL isSearch = page.kind == PLPageSearch, canGoBack = self.host.canGoBack;
    CGFloat barHeight = isSearch && !canGoBack ? 58 : 48;
    self.bar.frame = CGRectMake(0, statusBar, size.width, barHeight);
    self.backButton.hidden = !canGoBack;
    self.backButton.frame = CGRectMake(4, 2, 44, 44);
    self.barTitle.hidden = isSearch;
    self.barTitle.frame = CGRectMake(canGoBack ? 48 : 16, 2, size.width - (canGoBack ? 100 : 72), 44);
    self.barTitle.font = PLTapeFont(canGoBack ? 24 : 32, PLWeightBold);
    self.barTitle.text = page.kind == PLPageOpen ? nil : page.title;
    self.barShuffle.hidden = !page.shuffle || page.kind == PLPageOpen;
    self.barShuffle.frame = CGRectMake(size.width - 56, 2, 44, 44);
    self.searchBox.hidden = !isSearch;
    self.searchBox.frame = CGRectMake(16, 6, size.width - 32, 46);
    self.searchField.frame = CGRectMake(40, 0, size.width - 32 - 48, 46);
    CGFloat y = statusBar + barHeight;
    self.filters.hidden = !page.filters;
    self.filters.frame = CGRectMake(0, y + 2, size.width, 38);
    if (page.filters) y += 46;
    BOOL hasMini = [PLPlayer shared].song != nil;
    self.mini.hidden = !hasMini;
    CGFloat bottom = size.height - home - TabsHeight - (hasMini ? MiniHeight + 12 : 0);
    self.table.frame = CGRectMake(0, y, size.width, bottom - y);
    [self placeCovers];
}

#pragma mark - Pages

- (void)showPageFrom:(NSInteger)direction {
    [self showBars];
    [self layoutPage];
    [super showPageFrom:direction];
    if (direction && self.view.window) {
        CATransition *move = [CATransition animation];
        move.type = kCATransitionPush;
        move.subtype = direction > 0 ? kCATransitionFromRight : kCATransitionFromLeft;
        move.duration = 0.2;
        move.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [self.table.layer addAnimation:move forKey:nil];
    }
}

- (void)pageDidChange {
    [self showBars];
    [self layoutPage];
    [super pageDidChange];
}

- (void)showBars {
    PLPage *page = self.host.page;
    if (page.filters) [self.filters showPage:page palette:self.palette font:PLTapeFont(16, PLWeightSemiBold) height:38 corner:4];
    for (UIButton *button in self.tabButtons) {
        UIColor *color = button.tag == self.host.tab ? self.palette.accent : self.palette.dim;
        button.tintColor = color;
        [(UILabel *)[button viewWithTag:102] setTextColor:color];
        button.selected = button.tag == self.host.tab;
    }
    self.table.tableHeaderView = page.kind == PLPageOpen ? [self headerOfPage:page] : nil;
}

/// The cassette of an open playlist, with its keys.
- (UIView *)headerOfPage:(PLPage *)page {
    CGFloat width = self.view.bounds.size.width;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 214)];
    PLCassette *cassette = [[PLCassette alloc] initWithFrame:CGRectMake((width - 182) / 2, 0, 182, 117)];
    cassette.colors = page.colors;
    cassette.title = page.title;
    [header addSubview:cassette];
    UILabel *title = [self labelIn:header font:PLTapeFont(16, PLWeightMedium) color:self.palette.dim];
    title.text = page.detail;
    title.textAlignment = NSTextAlignmentCenter;
    title.frame = CGRectMake(16, 122, width - 32, 22);
    if (!page.play) {
        header.frame = CGRectMake(0, 0, width, 154);
        return header;
    }
    NSArray *kinds = @[ @[ @"Play", @"play" ], @[ @"Shuffle", @"shuffle" ] ];
    for (NSUInteger i = 0; i < 2; i++) {
        UIButton *button = [self textButton:kinds[i][0] icon:kinds[i][1] action:i ? @selector(shuffle) : @selector(play) in:header];
        button.frame = CGRectMake(16 + i * (width - 24) / 2, 152, (width - 40) / 2, 44);
        button.layer.cornerRadius = 4;
        button.backgroundColor = i ? self.palette.key : self.palette.accent;
        button.tintColor = i ? self.palette.ink : self.palette.accentInk;
        [button setTitleColor:button.tintColor forState:UIControlStateNormal];
    }
    header.frame = CGRectMake(0, 0, width, 204);
    return header;
}

- (void)play {
    if (self.host.page.play) self.host.page.play();
}

- (void)shuffle {
    if (self.host.page.shuffle) self.host.page.shuffle();
}

- (void)tabWasPicked:(UIButton *)button {
    [self.host selectTab:button.tag];
}

- (UITableViewCell *)cellForRow:(PLRow *)row at:(NSInteger)index {
    // Choices have parts of their own, which are not worth using again.
    NSString *identifier = row.kind == PLRowChoice ? @"choice" : @"row";
    PLTapeCell *cell = [self.table dequeueReusableCellWithIdentifier:identifier]
                           ?: [[PLTapeCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
    [cell showRow:row look:self];
    return cell;
}

- (CGFloat)heightOfRow:(PLRow *)row {
    switch (row.kind) {
        case PLRowSong: return 51;
        case PLRowList: return 63;
        case PLRowAction: return 50;
        case PLRowChoice: return [row.icon isEqualToString:@"look"] ? 158 : 84;
        case PLRowEqualizer: break;
        case PLRowNote: return PLHeightOfText(row.title, PLTapeNoteFont(), self.view.bounds.size.width - 32) + 20;
    }
    return 50;
}

#pragma mark - Now playing and lyrics

- (BOOL)showsSheets {
    return YES;
}

- (void)showSheet:(PLPage *)page {
    [self.sheet showPage:page];
}

- (void)openPlaying {
    self.host.screen = PLScreenNowPlaying;
}

- (void)closePlaying {
    self.host.screen = PLScreenPage;
}

- (void)openWords {
    self.host.screen = PLScreenLyrics;
}

- (void)heartWasPressed {
    [self.host toggleFavourite];
}

- (void)showScreenAnimated:(BOOL)animated {
    [super showScreenAnimated:animated];
    [self.view layoutIfNeeded];
    PLScreen screen = self.host.screen;
    if (screen == PLScreenNowPlaying) self.upNext.page = [self.host upNextPage];
    [self slide:self.playing shown:screen != PLScreenPage animated:animated];
    [self slide:self.words shown:screen == PLScreenLyrics animated:animated];
    [self playerDidMove];
}

- (void)slide:(UIView *)view shown:(BOOL)shown animated:(BOOL)animated {
    BOOL isThere = !view.hidden && CGAffineTransformIsIdentity(view.transform);
    if (shown ? isThere : view.hidden) return;
    CGAffineTransform below = CGAffineTransformMakeTranslation(0, self.view.bounds.size.height);
    if (view.hidden) view.transform = below;
    view.hidden = NO;
    void (^move)(void) = ^{ view.transform = shown ? CGAffineTransformIdentity : below; };
    void (^done)(BOOL) = ^(BOOL finished) {
        // It may have been opened again meanwhile.
        BOOL isWanted = view == self.words ? self.host.screen == PLScreenLyrics : self.host.screen != PLScreenPage;
        if (isWanted) return;
        view.hidden = YES;
        view.transform = CGAffineTransformIdentity;
        // The next time it begins with the large cover. Only now, so that nothing else moves while it goes away.
        if (view == self.playing) [self setIsExpandedNow:NO];
    };
    if (!animated || UIAccessibilityIsReduceMotionEnabled()) {
        move();
        return done(YES);
    }
    [UIView animateWithDuration:0.3
                          delay:0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                     animations:move
                     completion:done];
}

/// The player follows the finger down, and goes away if it was pulled far or fast enough.
- (void)playingWasPulled:(UIPanGestureRecognizer *)recognizer {
    CGFloat way = MAX(0, [recognizer translationInView:self.view].y), speed = [recognizer velocityInView:self.view].y;
    if (recognizer.state == UIGestureRecognizerStateChanged) {
        self.playing.transform = CGAffineTransformMakeTranslation(0, way);
        return;
    }
    if (recognizer.state == UIGestureRecognizerStateEnded && (way > 140 || (way > 20 && speed > 500))) return [self closePlaying];
    if (recognizer.state == UIGestureRecognizerStateBegan || recognizer.state == UIGestureRecognizerStatePossible) return;
    [UIView animateWithDuration:0.35
                          delay:0
         usingSpringWithDamping:0.85
          initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction
                     animations:^{ self.playing.transform = CGAffineTransformIdentity; }
                     completion:nil];
}

/// Only downwards, and not where a finger moves the list or the song.
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)recognizer {
    if (![recognizer isKindOfClass:[UIPanGestureRecognizer class]]) return YES;
    CGPoint velocity = [(UIPanGestureRecognizer *)recognizer velocityInView:self.view];
    CGPoint place = [recognizer locationInView:self.playing];
    BOOL isElsewhere = CGRectContainsPoint(self.upNext.frame, place) || (!self.isExpanded && CGRectContainsPoint(self.seekBar.frame, place));
    return velocity.y > fabs(velocity.x) && !isElsewhere;
}

- (void)playerDidChange {
    [super playerDidChange];
    PLPlayer *player = [PLPlayer shared];
    PLSong *song = player.song;
    // The cassette of an album has the same colours as its songs in the lists.
    NSUInteger number = PLNumberOfName(song.album ?: song.title);
    NSArray<UIColor *> *colors = PLTapeColors(number);
    self.mini.backgroundColor = self.wordsHeader.backgroundColor = colors[0];
    self.miniStripe.backgroundColor = self.wordsStripe.backgroundColor = colors[1];
    self.miniTitle.textColor = self.miniArtist.textColor = self.wordsTitle.textColor = self.wordsArtist.textColor = colors[2];
    self.miniPlay.tintColor = self.miniNext.tintColor = self.wordsClose.tintColor = colors[2];
    self.miniTitle.text = self.songTitle.text = self.wordsTitle.text = song ? song.title : @"Nothing is playing";
    self.miniArtist.text = self.songArtist.text = self.wordsArtist.text = player.isLoading ? @"Loading…" : song.artist ?: @"Unknown artist";
    [self.miniPlay setImage:PLIcon(player.isPlaying ? @"pause" : @"play", 22) forState:UIControlStateNormal];
    self.miniPlay.accessibilityLabel = player.isPlaying ? @"Pause" : @"Play";
    self.playingFrom.text = song.album ?: @"Now playing";
    self.cassette.colors = number;
    self.cassette.title = song.title;
    self.cassette.isTurning = player.isPlaying && !player.isLoading;
    [self showCover];
    if (self.host.screen == PLScreenNowPlaying) self.upNext.page = [self.host upNextPage];
    BOOL isFavourite = self.host.isFavourite;
    [self.heartButton setImage:PLIcon(isFavourite ? @"heartFull" : @"heart", 22) forState:UIControlStateNormal];
    self.heartButton.tintColor = isFavourite ? self.palette.accent : self.palette.ink;
    [self.keys update];
    [self.smallPlay setImage:PLIcon(player.isPlaying ? @"pause" : @"play", 24) forState:UIControlStateNormal];
    self.smallPlay.accessibilityLabel = player.isPlaying ? @"Pause" : @"Play";
    [self.wordsKeys update];
    [self layoutPage];
    [self playerDidMove];
}

- (void)playerDidMove {
    // Nothing of it is on the screen while a page is.
    if (self.host.screen == PLScreenPage) return;
    PLPlayer *player = [PLPlayer shared];
    if (self.host.screen == PLScreenLyrics) return [self.lyricsView update];
    self.cassette.progress = player.duration > 0 ? player.position / player.duration : 0;
    [self.seekBar update];
    if (self.isExpanded) [self layoutLineAt:self.smallLine.frame.origin.y];
}

- (void)lyricsDidChange {
    [self.lyricsView showLines:self.host.lyrics note:self.host.lyricsNote];
    [self playerDidMove];
}

@end
