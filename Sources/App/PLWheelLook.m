#import "PLWheelLookSubclass.h"

#import "PLMotion.h"
#import "PLPictures.h"
#import "PLPlayer.h"
#import "PLSong.h"
#import "PLText.h"

static const CGFloat WheelSize = 206, Frame = 2, StripHeight = 30;

static UIFont *NoteFont(PLPalette *palette) {
    return [palette fontOfSize:15 weight:PLWeightMedium];
}

#pragma mark - The wheel

@implementation PLWheelView {
    PLPalette *_palette;
    UIView *_hub, *_glow;
    UILabel *_menu;
    NSArray<UIImageView *> *_icons;
    PLWheelMotion *_motion;
    UISelectionFeedbackGenerator *_clicks;
    double _angle;
    NSTimeInterval _time;
    double _turned;
    PLWheelKey _key;
    BOOL _isTurning, _wasHeld, _isClassic;
}

- (instancetype)initWithPalette:(PLPalette *)palette {
    self = [super initWithFrame:CGRectZero];
    _palette = palette;
    _motion = [[PLWheelMotion alloc] init];
    _clicks = [[UISelectionFeedbackGenerator alloc] init];
    self.backgroundColor = palette.key;
    self.tintColor = palette.wheelInk;
    _glow = [[UIView alloc] init];
    _glow.backgroundColor = [self.tintColor colorWithAlphaComponent:0.14];
    _glow.layer.cornerRadius = 30;
    _glow.hidden = YES;
    [self addSubview:_glow];
    _menu = PLLabel([palette fontOfSize:15 weight:PLWeightBold], self.tintColor);
    _menu.text = @"Menu";
    _menu.textAlignment = NSTextAlignmentCenter;
    [self addSubview:_menu];
    NSMutableArray *icons = [NSMutableArray array];
    // Classic has the signs that small players had, and one for both play and pause.
    _isClassic = palette.selection != nil;
    if (_isClassic) _menu.text = @"MENU";
    for (NSString *name in _isClassic ? @[ @"skipBack", @"skipForward", @"playPause" ] : @[ @"previous", @"next", @"play" ]) {
        UIImageView *icon = [[UIImageView alloc] initWithImage:PLIcon(name, 22)];
        [self addSubview:icon];
        [icons addObject:icon];
    }
    _icons = icons;
    _hub = [[UIView alloc] init];
    _hub.backgroundColor = palette.hub;
    [self addSubview:_hub];
    return self;
}

- (void)setShowsPause:(BOOL)showsPause {
    _showsPause = showsPause;
    if (_isClassic) return;
    _icons[2].image = PLIcon(showsPause ? @"pause" : @"play", 22);
}

- (CGPoint)placeOfKey:(PLWheelKey)key {
    CGFloat middle = self.bounds.size.width / 2, away = middle * 0.7;
    switch (key) {
        case PLWheelMenu: return CGPointMake(middle, middle - away);
        case PLWheelPrevious: return CGPointMake(middle - away, middle);
        case PLWheelNext: return CGPointMake(middle + away, middle);
        case PLWheelPlay: return CGPointMake(middle, middle + away);
        case PLWheelCentre: return CGPointMake(middle, middle);
    }
    return CGPointZero;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat size = self.bounds.size.width, hub = round(size * 0.38);
    self.layer.cornerRadius = size / 2;
    _hub.bounds = CGRectMake(0, 0, hub, hub);
    _hub.center = CGPointMake(size / 2, size / 2);
    _hub.layer.cornerRadius = hub / 2;
    _menu.bounds = CGRectMake(0, 0, 70, 24);
    _menu.center = [self placeOfKey:PLWheelMenu];
    _icons[0].center = [self placeOfKey:PLWheelPrevious];
    _icons[1].center = [self placeOfKey:PLWheelNext];
    _icons[2].center = [self placeOfKey:PLWheelPlay];
    [self makeAccessible];
}

- (double)angleOf:(CGPoint)point {
    return atan2(point.y - self.bounds.size.height / 2, point.x - self.bounds.size.width / 2);
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    CGFloat middle = self.bounds.size.width / 2;
    return hypot(point.x - middle, point.y - middle) <= middle + 8;
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    CGPoint point = [touches.anyObject locationInView:self];
    CGFloat middle = self.bounds.size.width / 2;
    _angle = [self angleOf:point];
    _time = touches.anyObject.timestamp;
    _turned = 0;
    _isTurning = _wasHeld = NO;
    [_motion reset];
    [_clicks prepare];
    if (hypot(point.x - middle, point.y - middle) < _hub.bounds.size.width / 2) {
        _key = PLWheelCentre;
        _hub.alpha = 0.7;
    } else {
        // Quarters around the keys: right, below, left, above.
        NSInteger quarter = lround(_angle / M_PI_2);
        _key = quarter == 0 ? PLWheelNext : quarter == 1 ? PLWheelPlay : quarter == -1 ? PLWheelMenu : PLWheelPrevious;
        _glow.bounds = CGRectMake(0, 0, 60, 60);
        _glow.center = [self placeOfKey:_key];
        _glow.hidden = NO;
    }
    [self performSelector:@selector(wasHeld) withObject:nil afterDelay:0.6];
}

- (void)wasHeld {
    if (_isTurning || !self.onHold || !self.onHold(_key)) return;
    _wasHeld = YES;
    [self letGo];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_key == PLWheelCentre || _wasHeld) return;
    UITouch *touch = touches.anyObject;
    double angle = [self angleOf:[touch locationInView:self]], change = PLAngleBetween(_angle, angle);
    _turned += change;
    // A thumb that presses a key moves a little.
    if (!_isTurning && fabs(_turned) < 0.16) {
        _angle = angle;
        _time = touch.timestamp;
        return;
    }
    if (!_isTurning) {
        _isTurning = YES;
        _glow.hidden = YES;
        change = _turned;
    }
    NSInteger steps = [_motion stepsForAngle:change seconds:touch.timestamp - _time];
    _angle = angle;
    _time = touch.timestamp;
    if (!steps) return;
    // Newer phones can be felt. The iPhone 5s does nothing here.
    [_clicks selectionChanged];
    if (self.onTurn) self.onTurn(steps);
}

- (void)letGo {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(wasHeld) object:nil];
    _glow.hidden = YES;
    _hub.alpha = 1;
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self letGo];
    if (!_isTurning && !_wasHeld && self.onPress) self.onPress(_key);
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self letGo];
}

/// VoiceOver gets five buttons.
- (void)makeAccessible {
    NSArray *names = @[ @"Menu", @"Previous", @"Next", @"Play or pause", @"Choose" ];
    NSMutableArray *elements = [NSMutableArray array];
    for (NSUInteger i = 0; i < names.count; i++) {
        UIAccessibilityElement *element = [[UIAccessibilityElement alloc] initWithAccessibilityContainer:self];
        CGPoint place = [self placeOfKey:(PLWheelKey)i];
        element.accessibilityLabel = names[i];
        element.accessibilityTraits = UIAccessibilityTraitButton;
        element.accessibilityFrameInContainerSpace = CGRectMake(place.x - 24, place.y - 24, 48, 48);
        [elements addObject:element];
    }
    self.accessibilityElements = elements;
}

@end

#pragma mark - Rows

@interface PLWheelCell : UITableViewCell
@property (nonatomic) BOOL isPicked;
- (void)showRow:(PLRow *)row look:(PLWheelLook *)look;
@end

@implementation PLWheelCell {
    __weak PLWheelLook *_look;
    PLRow *_row;
    UIImageView *_picture, *_playing, *_behind, *_arrow;
    UILabel *_title, *_detail, *_value;
    UIButton *_button;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    _behind = [[UIImageView alloc] init];
    _arrow = [[UIImageView alloc] initWithImage:PLIcon(@"forward", 18)];
    _picture = [[UIImageView alloc] init];
    _picture.clipsToBounds = YES;
    _playing = [[UIImageView alloc] initWithImage:PLIcon(@"play", 12)];
    _title = [[UILabel alloc] init];
    _detail = [[UILabel alloc] init];
    _value = [[UILabel alloc] init];
    _value.textAlignment = NSTextAlignmentRight;
    _button = [UIButton buttonWithType:UIButtonTypeCustom];
    [_button addTarget:self action:@selector(buttonWasPressed) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *view in @[ _behind, _arrow, _picture, _playing, _title, _detail, _value, _button ]) [self.contentView addSubview:view];
    return self;
}

- (void)buttonWasPressed {
    if (_row.buttonAction) _row.buttonAction();
}

- (void)setIsPicked:(BOOL)isPicked {
    _isPicked = isPicked;
    [self colour];
}

- (void)colour {
    PLPalette *palette = _look.palette;
    BOOL isNote = _row.kind == PLRowNote;
    // A note cannot be chosen, but the wheel must show where it is.
    BOOL isFilled = self.isPicked && !isNote;
    UIColor *ink = isFilled ? palette.accentInk : palette.ink, *dim = isFilled ? palette.accentInk : palette.dim;
    self.backgroundColor = isFilled && !palette.selection ? palette.accent : [UIColor clearColor];
    _behind.image = palette.selection;
    _behind.hidden = !isFilled || !palette.selection;
    _arrow.hidden = _behind.hidden || !_row.opens || _value.text.length;
    _arrow.tintColor = ink;
    _title.textColor = isNote && !self.isPicked ? palette.dim : ink;
    _detail.textColor = dim;
    _value.textColor = _row.kind == PLRowChoice || _row.kind == PLRowAction ? ink : dim;
    _button.tintColor = _playing.tintColor = ink;
    _picture.tintColor = isFilled ? palette.accentInk : palette.accent;
}

- (void)showRow:(PLRow *)row look:(PLWheelLook *)look {
    _row = row;
    _look = look;
    BOOL isNote = row.kind == PLRowNote, isList = row.kind == PLRowList, hasCover = isList || row.kind == PLRowSong;
    PLPalette *palette = look.palette;
    _detail.font = [palette fontOfSize:13 weight:PLWeightMedium];
    _title.text = row.title;
    _title.numberOfLines = isNote ? 0 : 1;
    _title.font = isNote ? NoteFont(palette) : [palette fontOfSize:16 weight:PLWeightSemiBold];
    _detail.text = row.kind == PLRowSong ? row.detail ?: @"Unknown artist" : isList ? row.detail : nil;
    _value.text = isList ? nil : row.value;
    _value.font = row.kind == PLRowSong ? [palette fontOfSize:13 weight:PLWeightMedium] : [palette fontOfSize:15 weight:PLWeightSemiBold];
    _button.hidden = !row.buttonIcon;
    _button.userInteractionEnabled = row.buttonAction != nil;
    _button.accessibilityLabel = row.buttonLabel;
    [_button setImage:row.buttonIcon ? PLIcon(row.buttonIcon, 18) : nil forState:UIControlStateNormal];
    _picture.hidden = !hasCover && !(row.kind == PLRowAction && look.showsIcons);
    _picture.contentMode = hasCover ? UIViewContentModeScaleAspectFill : UIViewContentModeCenter;
    if (row.kind == PLRowAction) _picture.image = PLIcon(row.icon, 20);
    if (hasCover) {
        _picture.image = PLSunset(row.colors, 44);
        void (^show)(UIImage *) = ^(UIImage *image) {
            if (image && self->_row == row) self->_picture.image = image;
        };
        if (row.imageURL) {
            PLLoadPicture(row.imageURL, 44, show);
        } else {
            PLLoadCover(row.song, 44, show);
        }
    }
    self.isAccessibilityElement = !row.buttonAction;
    self.accessibilityLabel = [@[ row.title ?: @"", row.detail ?: @"", row.value ?: @"" ] componentsJoinedByString:@", "];
    self.accessibilityTraits = row.action ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    [self colour];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width, height = self.contentView.bounds.size.height, left = 12, right = width - 12;
    _behind.frame = self.contentView.bounds;
    _arrow.frame = CGRectMake(width - 24, (height - 18) / 2, 18, 18);
    if (_look.palette.selection && _row.opens && !_value.text.length) right -= 12;
    if (_row.kind == PLRowNote) {
        _playing.hidden = YES;
        _title.frame = CGRectMake(12, 0, width - 24, height);
        return;
    }
    if (!_button.hidden) {
        _button.frame = CGRectMake(width - 46, (height - 44) / 2, 44, 44);
        right = width - 44;
        _value.frame = CGRectZero;
    } else {
        CGFloat valueWidth = MIN(ceil([_value sizeThatFits:CGSizeZero].width), width / 2);
        _value.frame = CGRectMake(right - valueWidth, 0, valueWidth, height);
        if (valueWidth > 0) right -= valueWidth + 8;
    }
    _playing.hidden = ![_look isCurrent:_row];
    if (!_playing.hidden) {
        _playing.frame = CGRectMake(right - 14, height / 2 - 6, 12, 12);
        right -= 18;
    }
    if (_row.kind == PLRowList || _row.kind == PLRowSong) {
        CGFloat size = MIN(44, height - 8);
        _picture.frame = CGRectMake(12, (height - size) / 2, size, size);
        left = 24 + size;
    } else if (!_picture.hidden) {
        _picture.frame = CGRectMake(12, 0, 22, height);
        left = 44;
    }
    BOOL hasDetail = _detail.text.length > 0;
    _title.frame = CGRectMake(left, hasDetail ? height / 2 - 19 : 0, right - left, hasDetail ? 20 : height);
    _detail.frame = CGRectMake(left, height / 2 + 1, right - left, 17);
}

@end

#pragma mark - The look

@implementation PLWheelLook

- (void)viewDidLoad {
    [super viewDidLoad];
    PLPalette *palette = self.palette;
    self.display = [[UIView alloc] init];
    self.display.backgroundColor = palette.paper;
    self.display.layer.borderColor = palette.edge.CGColor;
    self.display.layer.borderWidth = Frame;
    self.display.layer.cornerRadius = 8;
    self.display.clipsToBounds = YES;
    [self.view addSubview:self.display];
    [self makeList];
    [self makePlaying];
    [self makeWords];

    self.volumeView = [[MPVolumeView alloc] initWithFrame:CGRectMake(-400, -400, 100, 30)];
    [self.view addSubview:self.volumeView];

    self.wheel = [[PLWheelView alloc] initWithPalette:palette];
    __weak typeof(self) weakSelf = self;
    self.wheel.onTurn = ^(NSInteger steps) { [weakSelf wheelTurned:steps]; };
    self.wheel.onPress = ^(PLWheelKey key) { [weakSelf wheelPressed:key]; };
    self.wheel.onHold = ^BOOL(PLWheelKey key) { return [weakSelf wheelHeld:key]; };
    [self.view addSubview:self.wheel];
}

- (UILabel *)labelIn:(UIView *)view size:(CGFloat)size weight:(PLWeight)weight color:(UIColor *)color {
    UILabel *label = PLLabel([self.palette fontOfSize:size weight:weight], color);
    [view addSubview:label];
    return label;
}

- (void)makeList {
    PLPalette *palette = self.palette;
    UIView *list = self.list = [[UIView alloc] init];
    [self.display addSubview:list];
    self.tabs = [[UIView alloc] init];
    [list addSubview:self.tabs];
    NSMutableArray *buttons = [NSMutableArray array];
    for (NSInteger i = 0; i < 4; i++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = i;
        button.accessibilityLabel = PLTabNames[i];
        [button addTarget:self action:@selector(tabWasPicked:) forControlEvents:UIControlEventTouchUpInside];
        UIImageView *icon = [[UIImageView alloc] initWithImage:PLIcon(PLTabIcons[i], 20)];
        icon.tag = 101;
        [button addSubview:icon];
        UILabel *label = [self labelIn:button size:13 weight:PLWeightSemiBold color:nil];
        label.text = PLTabNames[i];
        label.textAlignment = NSTextAlignmentCenter;
        label.tag = 102;
        [self.tabs addSubview:button];
        [buttons addObject:button];
    }
    self.tabButtons = buttons;

    self.header = [[UIView alloc] init];
    [list addSubview:self.header];
    self.headerBack = PLIconButton(@"back", 22, @"Back", self.host, @selector(goBack));
    self.headerShuffle = PLIconButton(@"shuffle", 22, @"Shuffle", self, @selector(shuffle));
    self.headerBack.tintColor = self.headerShuffle.tintColor = palette.ink;
    [self.header addSubview:self.headerBack];
    [self.header addSubview:self.headerShuffle];
    self.headerCover = [[UIImageView alloc] init];
    self.headerCover.contentMode = UIViewContentModeScaleAspectFill;
    self.headerCover.clipsToBounds = YES;
    [self.header addSubview:self.headerCover];
    self.headerTitle = [self labelIn:self.header size:17 weight:PLWeightBold color:palette.ink];
    self.headerDetail = [self labelIn:self.header size:13 weight:PLWeightMedium color:palette.dim];
    self.headerLine = [[UIView alloc] init];
    self.headerLine.backgroundColor = palette.line;
    [list addSubview:self.headerLine];

    self.searchBox = [[UIView alloc] init];
    self.searchBox.backgroundColor = palette.line;
    self.searchBox.layer.cornerRadius = 6;
    UIImageView *lens = [[UIImageView alloc] initWithImage:PLIcon(@"search", 18)];
    lens.tintColor = palette.ink;
    lens.frame = CGRectMake(12, 11, 18, 18);
    [self.searchBox addSubview:lens];
    self.searchField.font = [palette fontOfSize:16 weight:PLWeightSemiBold];
    self.searchField.textColor = self.searchField.tintColor = palette.ink;
    self.searchField.keyboardAppearance = palette.isLight ? UIKeyboardAppearanceLight : UIKeyboardAppearanceDark;
    self.searchField.attributedPlaceholder =
        [[NSAttributedString alloc] initWithString:@"Song, artist or link" attributes:@{ NSForegroundColorAttributeName : palette.dim }];
    [self.searchBox addSubview:self.searchField];
    [list addSubview:self.searchBox];
    self.filters = [[PLFilterBar alloc] init];
    self.filters.contentInset = UIEdgeInsetsMake(0, 10, 0, 10);
    [list addSubview:self.filters];
    [list addSubview:self.table];

    self.strip = [UIButton buttonWithType:UIButtonTypeCustom];
    self.strip.backgroundColor = palette.line;
    self.strip.tintColor = palette.ink;
    self.strip.titleLabel.font = [palette fontOfSize:13 weight:PLWeightSemiBold];
    self.strip.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.strip.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    self.strip.contentEdgeInsets = UIEdgeInsetsMake(0, 12, 0, 18);
    self.strip.titleEdgeInsets = UIEdgeInsetsMake(0, 8, 0, -8);
    [self.strip setTitleColor:palette.ink forState:UIControlStateNormal];
    [self.strip addTarget:self action:@selector(openPlaying) forControlEvents:UIControlEventTouchUpInside];
    [list addSubview:self.strip];
}

- (void)makePlaying {
    PLPalette *palette = self.palette;
    UIView *view = self.playing = [[UIView alloc] init];
    view.hidden = YES;
    [self.display addSubview:view];
    self.cover = [[UIImageView alloc] init];
    self.cover.contentMode = UIViewContentModeScaleAspectFill;
    self.cover.clipsToBounds = YES;
    [view addSubview:self.cover];
    self.songTitle = [self labelIn:view size:20 weight:PLWeightBold color:palette.ink];
    self.songTitle.numberOfLines = 3;
    self.songArtist = [self labelIn:view size:15 weight:PLWeightMedium color:palette.dim];
    self.songArtist.numberOfLines = 2;
    self.songAlbum = [self labelIn:view size:13 weight:PLWeightMedium color:palette.dim];
    self.songAlbum.numberOfLines = 2;
    self.seekBar = [[PLSeekBar alloc] initWithPalette:palette font:[palette fontOfSize:13 weight:PLWeightMedium]];
    [view addSubview:self.seekBar];
    PLPlayer *player = [PLPlayer shared];
    self.playingKeys = @[
        PLIconButton(@"shuffle", 22, @"Shuffle", player, @selector(toggleShuffle)),
        PLIconButton(@"heart", 22, @"Favourite", self.host, @selector(toggleFavourite)),
        PLIconButton(@"lyrics", 22, @"Lyrics", self, @selector(openWords)),
        PLIconButton(@"queue", 22, @"Up next", self.host, @selector(openQueue)),
        PLIconButton(@"repeat", 22, @"Repeat", player, @selector(changeRepeat)),
    ];
    for (UIButton *button in self.playingKeys) [view addSubview:button];
}

- (void)makeWords {
    UIView *view = self.words = [[UIView alloc] init];
    view.hidden = YES;
    view.backgroundColor = self.palette.paper;
    [self.display addSubview:view];
    self.wordsTitle = [self labelIn:view size:14 weight:PLWeightSemiBold color:self.palette.dim];
    self.wordsClose = PLIconButton(@"down", 22, @"Close lyrics", self, @selector(openPlaying));
    self.wordsClose.tintColor = self.palette.ink;
    [view addSubview:self.wordsClose];
    self.lyricsView = [[PLLyricsView alloc] initWithPalette:self.palette onPaper:NO];
    [view addSubview:self.lyricsView];
}

- (void)placeParts {
    CGSize size = self.view.bounds.size;
    CGFloat statusBar = self.topInset, height = size.height - self.bottomInset;
    CGFloat wheel = MIN(WheelSize + MAX(0, height - (statusBar - 20) - 568) / 3, size.width - 60);
    self.wheel.frame = CGRectMake((size.width - wheel) / 2, height - wheel - 9, wheel, wheel);
    self.display.frame = CGRectMake(10, statusBar + 2, size.width - 20, height - wheel - 18 - statusBar - 2);
}

- (CGRect)contentRect {
    return CGRectInset(self.display.bounds, Frame, Frame);
}

- (BOOL)showsIcons {
    return YES;
}

- (void)leaveTab {
    [self.host selectTab:(self.host.tab + 1) % 4];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self placeParts];
    CGRect inside = [self contentRect];
    self.list.frame = self.playing.frame = self.words.frame = inside;
    [self layoutPage];

    CGFloat width = inside.size.width, height = inside.size.height, coverSize = MIN(round(width / 2), height - 130), text = coverSize + 28;
    // In the middle of the space above the seek bar.
    CGFloat top = 12 + MAX(0, round((height - 48 - 52 - 12 - coverSize) / 2));
    self.cover.frame = CGRectMake(14, top, coverSize, coverSize);
    [self layoutSongTextsAt:CGPointMake(text, top) width:width - text - 10 height:coverSize];
    self.seekBar.frame = CGRectMake(14, height - 48 - 52, width - 28, 44);
    CGFloat step = (width - 12) / 5;
    for (NSUInteger i = 0; i < 5; i++) self.playingKeys[i].frame = CGRectMake(6 + i * step, height - 48, step, 44);

    self.wordsTitle.frame = CGRectMake(14, 0, width - 14 - 50, 44);
    self.wordsClose.frame = CGRectMake(width - 48, 0, 44, 44);
    self.lyricsView.frame = CGRectMake(0, 44, width, height - 44);
}

- (void)layoutSongTextsAt:(CGPoint)place width:(CGFloat)width height:(CGFloat)height {
    NSArray<UILabel *> *labels = @[ self.songTitle, self.songArtist, self.songAlbum ];
    CGFloat heights[3], total = 0;
    for (NSUInteger i = 0; i < 3; i++) {
        heights[i] = labels[i].text.length ? ceil([labels[i] sizeThatFits:CGSizeMake(width, 200)].height) : 0;
        total += heights[i] + (i && heights[i] ? 7 : 0);
    }
    CGFloat y = place.y + MAX(0, (height - total) / 2);
    for (NSUInteger i = 0; i < 3; i++) {
        labels[i].frame = CGRectMake(place.x, y, width, heights[i]);
        y += heights[i] + (heights[i] ? 7 : 0);
    }
}

- (void)layoutPage {
    PLPage *page = self.host.page;
    CGFloat width = self.list.bounds.size.width, height = self.list.bounds.size.height;
    BOOL canGoBack = self.host.canGoBack, isOpen = page.kind == PLPageOpen, isSearch = page.kind == PLPageSearch;
    CGFloat y = canGoBack ? (isOpen ? 72 : 44) : 50;
    self.tabs.hidden = canGoBack;
    self.tabs.frame = CGRectMake(0, 0, width, 50);
    for (UIButton *button in self.tabButtons) {
        button.frame = CGRectMake(button.tag * width / 4, 0, width / 4, 50);
        [button viewWithTag:101].frame = CGRectMake((width / 4 - 20) / 2, 7, 20, 20);
        [button viewWithTag:102].frame = CGRectMake(0, 29, width / 4, 17);
    }
    self.header.hidden = !canGoBack;
    self.header.frame = CGRectMake(0, 0, width, y);
    self.headerBack.frame = CGRectMake(0, (y - 44) / 2, 40, 44);
    self.headerCover.hidden = !isOpen;
    self.headerCover.frame = CGRectMake(40, 10, 52, 52);
    self.headerShuffle.hidden = !page.shuffle;
    self.headerShuffle.frame = CGRectMake(width - 48, (y - 44) / 2, 44, 44);
    CGFloat left = isOpen ? 102 : 40, right = page.shuffle ? 50 : 12;
    self.headerTitle.frame = CGRectMake(left, isOpen ? 13 : 0, width - left - right, isOpen ? 24 : 44);
    self.headerDetail.frame = CGRectMake(left, 38, width - left - right, 18);
    self.headerDetail.hidden = !isOpen;
    self.headerLine.frame = CGRectMake(0, y - 1, width, 1);
    self.searchBox.hidden = !isSearch;
    if (isSearch) {
        self.searchBox.frame = CGRectMake(10, y + 6, width - 20, 40);
        self.searchField.frame = CGRectMake(40, 0, width - 20 - 46, 40);
        y += 50;
    }
    self.filters.hidden = !page.filters;
    if (page.filters) {
        self.filters.frame = CGRectMake(0, y + 5, width, 30);
        y += 40;
    }
    BOOL hasStrip = [PLPlayer shared].song != nil;
    self.strip.hidden = !hasStrip;
    self.strip.frame = CGRectMake(0, height - StripHeight, width, StripHeight);
    self.table.frame = CGRectMake(0, y, width, height - y - (hasStrip ? StripHeight : 0));
    [self placeCovers];
}

- (UIColor *)pageColor {
    return self.palette.paper;
}

#pragma mark - Pages

- (void)showPageFrom:(NSInteger)direction {
    [self showBars];
    [self layoutPage];
    [super showPageFrom:direction];
    [self keepSelectionInside];
    if (direction && self.view.window) {
        CATransition *move = [CATransition animation];
        move.type = kCATransitionPush;
        move.subtype = direction > 0 ? kCATransitionFromRight : kCATransitionFromLeft;
        move.duration = 0.2;
        [self.list.layer addAnimation:move forKey:nil];
    }
}

- (void)pageDidChange {
    [self showBars];
    [self layoutPage];
    [super pageDidChange];
    [self keepSelectionInside];
}

- (void)showBars {
    PLPage *page = self.host.page;
    for (UIButton *button in self.tabButtons) {
        UIColor *color = button.tag == self.host.tab ? self.palette.ink : self.palette.dim;
        button.tintColor = color;
        [(UILabel *)[button viewWithTag:102] setTextColor:color];
        button.selected = button.tag == self.host.tab;
    }
    self.headerTitle.text = page.title;
    self.headerDetail.text = page.detail;
    if (page.filters) [self.filters showPage:page palette:self.palette font:[self.palette fontOfSize:13 weight:PLWeightSemiBold] height:30 corner:15];
    if (page.kind == PLPageOpen) {
        self.headerCover.image = PLSunset(page.colors, 52);
        __weak typeof(self) weakSelf = self;
        void (^show)(UIImage *) = ^(UIImage *image) {
            if (image && weakSelf.host.page == page) weakSelf.headerCover.image = image;
        };
        if (page.imageURL) {
            PLLoadPicture(page.imageURL, 52, show);
        } else {
            PLLoadCover(page.coverSong, 52, show);
        }
    }
}

- (void)shuffle {
    if (!self.host.page.shuffle) return;
    self.host.page.shuffle();
    [self openPlaying];
}

- (void)tabWasPicked:(UIButton *)button {
    [self.host selectTab:button.tag];
}

/// The wheel is quick enough for long lists, and the letters would be in the way of the selection.
- (NSArray<NSString *> *)sectionIndexTitlesForTableView:(UITableView *)tableView {
    return nil;
}

- (void)didPickSong {
    [self openPlaying];
}

- (UITableViewCell *)cellForRow:(PLRow *)row at:(NSInteger)index {
    PLWheelCell *cell = [self.table dequeueReusableCellWithIdentifier:@"row"]
                            ?: [[PLWheelCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"row"];
    [cell showRow:row look:self];
    cell.isPicked = index == self.host.page.selectedRow;
    return cell;
}

- (CGFloat)heightOfRow:(PLRow *)row {
    if (row.kind == PLRowList) return 58;
    if (row.kind != PLRowNote) return 48;
    CGRect rect = [row.title boundingRectWithSize:CGSizeMake(self.list.bounds.size.width - 24, CGFLOAT_MAX)
                                          options:NSStringDrawingUsesLineFragmentOrigin
                                       attributes:@{ NSFontAttributeName : NoteFont(self.palette) }
                                          context:nil];
    return ceil(rect.size.height) + 18;
}

- (void)pickRowAt:(NSInteger)index {
    [self select:index scroll:NO];
    [super pickRowAt:index];
}

/// Rows can go away under the selection.
- (void)keepSelectionInside {
    PLPage *page = self.host.page;
    NSInteger last = MAX(0, (NSInteger)page.rows.count - 1);
    if (page.selectedRow > last) [self select:last scroll:YES];
}

- (void)select:(NSInteger)index scroll:(BOOL)scroll {
    PLPage *page = self.host.page;
    if (!page.rows.count) return;
    index = MIN(MAX(index, 0), (NSInteger)page.rows.count - 1);
    NSInteger before = page.selectedRow;
    page.selectedRow = index;
    if (self.showsCovers) return [self moveCoversTo:index];
    for (NSNumber *place in @[ @(before), @(index) ]) {
        if (place.integerValue >= (NSInteger)page.rows.count) continue;
        PLWheelCell *cell = [self.table cellForRowAtIndexPath:[self pathOfIndex:place.integerValue]];
        if ([cell isKindOfClass:[PLWheelCell class]]) cell.isPicked = place.integerValue == index;
    }
    if (scroll) [self.table scrollToRowAtIndexPath:[self pathOfIndex:index] atScrollPosition:UITableViewScrollPositionNone animated:NO];
}

#pragma mark - The wheel

- (void)wheelTurned:(NSInteger)steps {
    [self.view endEditing:YES];
    if (self.host.screen == PLScreenLyrics) return [self.lyricsView scrollLines:steps];
    if (self.host.screen == PLScreenNowPlaying) return [self changeVolumeBy:steps * 0.03f];
    if (self.showsCovers) return [self select:self.host.page.selectedRow + steps scroll:YES];
    // After scrolling with a finger, the wheel goes on where the user is looking.
    NSArray<NSIndexPath *> *visible = self.table.indexPathsForVisibleRows;
    NSInteger selected = self.host.page.selectedRow;
    if (visible.count) {
        NSInteger first = [self indexOfPath:visible.firstObject], last = [self indexOfPath:visible.lastObject];
        if (selected < first - 1 || selected > last + 1) selected = steps > 0 ? first - 1 : last + 1;
    }
    [self select:selected + steps scroll:YES];
}

- (void)wheelPressed:(PLWheelKey)key {
    [self.view endEditing:YES];
    PLPlayer *player = [PLPlayer shared];
    PLScreen screen = self.host.screen;
    switch (key) {
        case PLWheelMenu:
            if (screen == PLScreenLyrics) {
                self.host.screen = PLScreenNowPlaying;
            } else if (screen == PLScreenNowPlaying) {
                self.host.screen = PLScreenPage;
            } else if (self.host.canGoBack) {
                [self.host goBack];
            } else {
                [self leaveTab];
            }
            break;
        case PLWheelPrevious: [player previous]; break;
        case PLWheelNext: [player next]; break;
        case PLWheelPlay: [player toggle]; break;
        case PLWheelCentre:
            if (screen == PLScreenPage) {
                [self pickRowAt:self.host.page.selectedRow];
            } else {
                self.host.screen = screen == PLScreenLyrics ? PLScreenNowPlaying : PLScreenLyrics;
            }
            break;
    }
}

- (BOOL)wheelHeld:(PLWheelKey)key {
    if (key == PLWheelCentre && self.host.screen == PLScreenPage) {
        [self holdRowAt:self.host.page.selectedRow];
        return YES;
    }
    if (key == PLWheelPlay && [PLPlayer shared].song && self.host.screen == PLScreenPage) {
        [self openPlaying];
        return YES;
    }
    return NO;
}

- (void)changeVolumeBy:(float)change {
    for (UIView *view in self.volumeView.subviews) {
        if (![view isKindOfClass:[UISlider class]]) continue;
        UISlider *slider = (UISlider *)view;
        float volume = MIN(MAX(slider.value + change, 0), 1);
        [slider setValue:volume animated:NO];
        [slider sendActionsForControlEvents:UIControlEventValueChanged];
        [self.host say:[NSString stringWithFormat:@"Volume %.0f%%", volume * 100]];
    }
}

#pragma mark - Now playing and lyrics

- (void)openPlaying {
    self.host.screen = PLScreenNowPlaying;
}

- (void)openWords {
    self.host.screen = PLScreenLyrics;
}

- (void)showScreenAnimated:(BOOL)animated {
    [super showScreenAnimated:animated];
    PLScreen screen = self.host.screen;
    self.list.hidden = screen != PLScreenPage;
    self.playing.hidden = screen != PLScreenNowPlaying;
    self.words.hidden = screen != PLScreenLyrics;
    if (animated) {
        CATransition *fade = [CATransition animation];
        fade.duration = 0.15;
        [self.display.layer addAnimation:fade forKey:nil];
    }
    [self playerDidMove];
}

- (void)playerDidChange {
    [super playerDidChange];
    PLPlayer *player = [PLPlayer shared];
    PLSong *song = player.song;
    self.wheel.showsPause = player.isPlaying;
    [self.strip setImage:PLIcon(player.isPlaying ? @"play" : @"pause", 12) forState:UIControlStateNormal];
    [self.strip setTitle:song.artist ? [NSString stringWithFormat:@"%@, %@", song.title, song.artist] : song.title forState:UIControlStateNormal];
    self.songTitle.text = song ? song.title : @"Nothing is playing";
    self.songArtist.text = player.isLoading ? @"Loading…" : song.artist;
    self.songAlbum.text = song.album;
    self.wordsTitle.text = song.title;
    self.cover.image = PLSunset(PLNumberOfName(song.album ?: song.title), 148);
    __weak typeof(self) weakSelf = self;
    CGFloat points = MAX(148, round(self.cover.bounds.size.width));
    PLLoadCover(song, points, ^(UIImage *image) {
        if (image && [PLPlayer shared].song == song) weakSelf.cover.image = image;
    });
    void (^light)(NSUInteger, BOOL, NSString *) = ^(NSUInteger key, BOOL isOn, NSString *icon) {
        self.playingKeys[key].tintColor = isOn ? self.palette.accent : self.palette.ink;
        [self.playingKeys[key] setImage:PLIcon(icon, 22) forState:UIControlStateNormal];
    };
    BOOL isFavourite = self.host.isFavourite;
    light(0, player.queue.shuffled, @"shuffle");
    light(1, isFavourite, isFavourite ? @"heartFull" : @"heart");
    light(2, NO, @"lyrics");
    light(3, NO, @"queue");
    light(4, player.queue.repeat != PLRepeatOff, player.queue.repeat == PLRepeatOne ? @"repeatOne" : @"repeat");
    [self.view setNeedsLayout];
    [self playerDidMove];
}

- (void)playerDidMove {
    if (self.host.screen == PLScreenNowPlaying) [self.seekBar update];
    if (self.host.screen == PLScreenLyrics) [self.lyricsView update];
}

- (void)lyricsDidChange {
    [self.lyricsView showLines:self.host.lyrics note:self.host.lyricsNote];
}

@end
