#import "PLTapeLook.h"

#import "PLPictures.h"
#import "PLPlayer.h"
#import "PLSong.h"
#import "PLText.h"

static const CGFloat TabsHeight = 54, MiniHeight = 52, KeysHeight = 46;

/// Fits a text into a width by lines.
static CGFloat HeightOfText(NSString *text, UIFont *font, CGFloat width) {
    CGRect rect = [text boundingRectWithSize:CGSizeMake(width, CGFLOAT_MAX)
                                     options:NSStringDrawingUsesLineFragmentOrigin
                                  attributes:@{ NSFontAttributeName : font }
                                     context:nil];
    return ceil(rect.size.height);
}

static UIFont *NoteFont(void) {
    return PLTapeFont(18, PLWeightMedium);
}

#pragma mark - Keys

/// A key of the deck. It stays down while `isDown`.
@interface PLPianoKey : UIButton
@property (nonatomic, strong) PLPalette *palette;
@property (nonatomic) BOOL isDown;
/// Lit when its function is on.
@property (nonatomic) BOOL isLit;
@end

@implementation PLPianoKey

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.opaque = NO;
    self.adjustsImageWhenHighlighted = NO;
    return self;
}

- (void)setIsDown:(BOOL)isDown {
    _isDown = isDown;
    [self refresh];
}

- (void)setIsLit:(BOOL)isLit {
    _isLit = isLit;
    [self refresh];
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [self refresh];
}

- (void)refresh {
    BOOL down = self.highlighted || self.isDown;
    self.tintColor = self.isDown ? self.palette.accentInk : self.isLit ? self.palette.accent : self.palette.ink;
    self.imageEdgeInsets = UIEdgeInsetsMake(down ? 2 : 0, 0, down ? 1 : 4, 0);
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    BOOL down = self.highlighted || self.isDown;
    CGFloat height = self.bounds.size.height, width = self.bounds.size.width, top = down ? 2 : 0, edge = down ? 1 : 4;
    void (^fill)(CGFloat, CGFloat, UIColor *) = ^(CGFloat y, CGFloat bottom, UIColor *color) {
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, y, width, bottom - y)
                                                   byRoundingCorners:UIRectCornerBottomLeft | UIRectCornerBottomRight
                                                         cornerRadii:CGSizeMake(8, 8)];
        [color setFill];
        [path fill];
    };
    fill(top, height, self.palette.edge);
    fill(top, height - edge, self.isDown ? self.palette.accent : self.palette.key);
}

@end

@interface PLPianoKeys : UIView
- (instancetype)initWithPalette:(PLPalette *)palette;
- (void)update;
@end

@implementation PLPianoKeys {
    NSArray<PLPianoKey *> *_keys;
}

- (instancetype)initWithPalette:(PLPalette *)palette {
    self = [super initWithFrame:CGRectZero];
    PLPlayer *player = [PLPlayer shared];
    NSArray *kinds = @[ @[ @"previous", @"Previous", @"previous" ], @[ @"play", @"Play", @"toggle" ], @[ @"next", @"Next", @"next" ],
                        @[ @"shuffle", @"Shuffle", @"toggleShuffle" ], @[ @"repeat", @"Repeat", @"changeRepeat" ] ];
    NSMutableArray *keys = [NSMutableArray array];
    for (NSArray<NSString *> *kind in kinds) {
        PLPianoKey *key = [[PLPianoKey alloc] initWithFrame:CGRectZero];
        key.palette = palette;
        key.accessibilityLabel = kind[1];
        [key setImage:PLIcon(kind[0], 24) forState:UIControlStateNormal];
        [key addTarget:player action:NSSelectorFromString(kind[2]) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:key];
        [keys addObject:key];
    }
    _keys = keys;
    [self update];
    return self;
}

- (void)update {
    PLPlayer *player = [PLPlayer shared];
    [_keys[1] setImage:PLIcon(player.isPlaying ? @"pause" : @"play", 24) forState:UIControlStateNormal];
    _keys[1].accessibilityLabel = player.isPlaying ? @"Pause" : @"Play";
    _keys[1].isDown = player.isPlaying;
    _keys[3].isLit = player.queue.shuffled;
    _keys[4].isLit = player.queue.repeat != PLRepeatOff;
    [_keys[4] setImage:PLIcon(player.queue.repeat == PLRepeatOne ? @"repeatOne" : @"repeat", 24) forState:UIControlStateNormal];
    for (PLPianoKey *key in _keys) [key refresh];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    // The play key is the widest.
    CGFloat unit = (self.bounds.size.width - 28 - 4 * 5) / 5.4, x = 14;
    for (NSUInteger i = 0; i < _keys.count; i++) {
        CGFloat width = i == 1 ? unit * 1.4 : unit;
        _keys[i].frame = CGRectMake(x, 0, width, self.bounds.size.height);
        x += width + 5;
    }
}

@end

#pragma mark - Rows

@interface PLTapeCell : UITableViewCell
- (void)showRow:(PLRow *)row look:(PLTapeLook *)look;
@end

@implementation PLTapeCell {
    __weak PLTapeLook *_look;
    PLRow *_row;
    UIImageView *_picture;
    UILabel *_title, *_detail, *_value, *_caption;
    UIButton *_button;
    UIView *_line, *_spine, *_stripe, *_secondStripe, *_paper;
    NSMutableArray<UIView *> *_choices;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    self.backgroundColor = [UIColor clearColor];
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    UIView *content = self.contentView;
    UIView * (^add)(UIView *) = ^UIView *(UIView *view) {
        [content addSubview:view];
        return view;
    };
    _spine = add([[UIView alloc] init]);
    _spine.layer.cornerRadius = 4;
    _spine.clipsToBounds = YES;
    _stripe = add([[UIView alloc] init]);
    _secondStripe = add([[UIView alloc] init]);
    _paper = add([[UIView alloc] init]);
    _paper.backgroundColor = PLHex(0xfffdf6);
    [_spine addSubview:_stripe];
    [_spine addSubview:_secondStripe];
    [_spine addSubview:_paper];
    _line = add([[UIView alloc] init]);
    _picture = (UIImageView *)add([[UIImageView alloc] init]);
    _picture.layer.cornerRadius = 3;
    _picture.clipsToBounds = YES;
    _title = (UILabel *)add([[UILabel alloc] init]);
    _detail = (UILabel *)add([[UILabel alloc] init]);
    _value = (UILabel *)add([[UILabel alloc] init]);
    _caption = (UILabel *)add([[UILabel alloc] init]);
    _button = [UIButton buttonWithType:UIButtonTypeCustom];
    [_button addTarget:self action:@selector(buttonWasPressed) forControlEvents:UIControlEventTouchUpInside];
    add(_button);
    _choices = [NSMutableArray array];
    return self;
}

- (void)buttonWasPressed {
    if (_row.buttonAction) _row.buttonAction();
}

- (void)choiceWasPicked:(UIButton *)button {
    if (_row.choose) _row.choose(button.tag);
}

- (void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    [super setHighlighted:highlighted animated:animated];
    self.contentView.alpha = highlighted && _row.action ? 0.6 : 1;
}

- (void)showRow:(PLRow *)row look:(PLTapeLook *)look {
    _row = row;
    _look = look;
    PLPalette *palette = look.palette;
    BOOL isList = row.kind == PLRowList, isSong = row.kind == PLRowSong, isNote = row.kind == PLRowNote, isChoice = row.kind == PLRowChoice;
    for (UIView *view in _choices) [view removeFromSuperview];
    [_choices removeAllObjects];

    _title.text = row.title;
    _title.numberOfLines = isNote ? 0 : 1;
    _title.font = isList ? PLHandFont(21) : isNote ? NoteFont() : isChoice ? PLTapeFont(17, PLWeightSemiBold) : PLTapeFont(18, PLWeightSemiBold);
    _title.textColor = isList ? PLHex(0x2b2540) : isNote || isChoice ? palette.dim : palette.ink;
    _detail.text = isSong ? row.detail ?: @"Unknown artist" : nil;
    _detail.font = PLTapeFont(14, PLWeightMedium);
    _detail.textColor = palette.dim;
    _value.text = isChoice || (isList && row.imageURL) ? nil : row.value;
    _value.font = isList ? PLTapeFont(20, PLWeightBold) : PLTapeFont(15, PLWeightMedium);
    _value.textAlignment = isList ? NSTextAlignmentCenter : NSTextAlignmentRight;
    _caption.text = isList && _value.text ? ([row.value isEqualToString:@"1"] ? @"song" : @"songs") : nil;
    _caption.font = PLTapeFont(13, PLWeightSemiBold);
    _caption.textAlignment = NSTextAlignmentCenter;
    _line.backgroundColor = palette.line;
    _line.hidden = isList || isNote || isChoice;

    NSArray<UIColor *> *colors = PLTapeColors(row.colors);
    _spine.hidden = !isList;
    _spine.backgroundColor = colors[0];
    _stripe.backgroundColor = colors[1];
    _secondStripe.backgroundColor = colors[2];
    _value.textColor = _caption.textColor = isList ? colors[2] : palette.dim;

    _button.hidden = !row.buttonIcon;
    _button.userInteractionEnabled = row.buttonAction != nil;
    [_button setImage:row.buttonIcon ? PLIcon(row.buttonIcon, 20) : nil forState:UIControlStateNormal];
    _button.tintColor = row.buttonAction ? palette.ink : palette.accent;
    _button.accessibilityLabel = row.buttonLabel;

    _picture.hidden = isNote || isChoice || (isList && !row.imageURL);
    _picture.contentMode = row.kind == PLRowAction ? UIViewContentModeCenter : UIViewContentModeScaleAspectFill;
    _picture.tintColor = palette.accent;
    if (row.kind == PLRowAction) {
        _picture.image = PLIcon(row.icon, 22);
    } else if (!_picture.hidden) {
        _picture.image = PLStripes(row.colors, 40);
        void (^show)(UIImage *) = ^(UIImage *image) {
            if (image && self->_row == row) self->_picture.image = image;
        };
        if (isSong) {
            PLLoadCover(row.song, 40, show);
        } else {
            PLLoadPicture(row.imageURL, 40, show);
        }
    }
    if (isChoice) [self addChoices];
    self.isAccessibilityElement = !isChoice && !row.buttonAction;
    self.accessibilityLabel = [@[ row.title ?: @"", row.detail ?: @"", row.value ?: @"" ] componentsJoinedByString:@", "];
    self.accessibilityTraits = row.action ? UIAccessibilityTraitButton : UIAccessibilityTraitStaticText;
    [self setNeedsLayout];
}

- (void)addChoices {
    PLPalette *palette = _look.palette;
    BOOL isLook = [_row.icon isEqualToString:@"look"];
    for (NSUInteger i = 0; i < _row.choices.count; i++) {
        BOOL isOn = (NSInteger)i == _row.choice;
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = (NSInteger)i;
        button.layer.cornerRadius = isLook ? 8 : 4;
        button.clipsToBounds = YES;
        button.titleLabel.font = PLTapeFont(17, PLWeightSemiBold);
        [button setTitle:_row.choices[i] forState:UIControlStateNormal];
        if (isOn) button.accessibilityTraits |= UIAccessibilityTraitSelected;
        if (isLook) {
            button.backgroundColor = i == 0 ? palette.paper : i == 1 ? PLHex(palette.isLight ? 0xdbe7fd : 0x1b2f63) : PLHex(palette.isLight ? 0xc9cbd0 : 0x000000);
            button.layer.borderWidth = 3;
            button.layer.borderColor = (isOn ? palette.accent : [UIColor clearColor]).CGColor;
            button.contentVerticalAlignment = UIControlContentVerticalAlignmentBottom;
            button.titleEdgeInsets = UIEdgeInsetsMake(0, 0, 6, 0);
            [button setTitleColor:palette.ink forState:UIControlStateNormal];
            UIView *picture = [self pictureOfLook:i];
            picture.tag = 101;
            [button addSubview:picture];
        } else {
            button.backgroundColor = isOn ? palette.accent : palette.key;
            [button setTitleColor:isOn ? palette.accentInk : palette.ink forState:UIControlStateNormal];
        }
        [button addTarget:self action:@selector(choiceWasPicked:) forControlEvents:UIControlEventTouchUpInside];
        [self.contentView addSubview:button];
        [_choices addObject:button];
    }
}

/// A small picture of a look, 78 points wide.
- (UIView *)pictureOfLook:(NSUInteger)look {
    if (look == 0) {
        PLCassette *cassette = [[PLCassette alloc] initWithFrame:CGRectMake(0, 0, 78, 50)];
        cassette.progress = 0.3;
        return cassette;
    }
    BOOL isLight = _look.palette.isLight, isClassic = look == 2;
    PLPalette *palette = isClassic ? [PLPalette classic:isLight] : [PLPalette wheel:isLight];
    UIView * (^part)(CGRect, CGFloat, UIColor *) = ^UIView *(CGRect frame, CGFloat corner, UIColor *color) {
        UIView *view = [[UIView alloc] initWithFrame:frame];
        view.backgroundColor = color;
        view.layer.cornerRadius = corner;
        view.userInteractionEnabled = NO;
        return view;
    };
    UIView *picture = part(CGRectMake(0, 0, 78, 74), 0, [UIColor clearColor]);
    if (!isClassic) {
        [picture addSubview:part(CGRectMake(9, 7, 60, 60), 30, isLight ? [UIColor whiteColor] : palette.key)];
        [picture addSubview:part(CGRectMake(27, 25, 24, 24), 12, palette.hub)];
        return picture;
    }
    [picture addSubview:part(CGRectMake(16, 0, 46, 74), 6, palette.hub)];
    [picture addSubview:part(CGRectMake(20, 4, 38, 29), 2, palette.paper)];
    [picture addSubview:part(CGRectMake(20, 9, 19, 5), 0, palette.accent)];
    [picture addSubview:part(CGRectMake(23, 38, 32, 32), 16, palette.key)];
    [picture addSubview:part(CGRectMake(33, 48, 12, 12), 6, palette.hub)];
    return picture;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.contentView.bounds.size.width, height = self.contentView.bounds.size.height, right = width - 16;
    switch (_row.kind) {
        case PLRowNote:
            _title.frame = CGRectMake(16, 0, width - 32, height);
            return;
        case PLRowChoice: {
            _title.frame = CGRectMake(16, 6, width - 32, 22);
            CGFloat each = (width - 32 - 8 * (_choices.count - 1)) / _choices.count;
            for (NSUInteger i = 0; i < _choices.count; i++) {
                _choices[i].frame = CGRectMake(16 + i * (each + 8), 32, each, height - 40);
                [_choices[i] viewWithTag:101].center = CGPointMake(each / 2, 46);
            }
            return;
        }
        case PLRowList: {
            _spine.frame = CGRectMake(10, 0, width - 20, height - 7);
            CGFloat spineHeight = height - 7, spineWidth = width - 20;
            _stripe.frame = CGRectMake(0, 0, 14, spineHeight);
            _secondStripe.frame = CGRectMake(14, 0, 7, spineHeight);
            BOOL hasEnd = _row.imageURL || _value.text;
            CGFloat end = hasEnd ? 50 : 8;
            _paper.frame = CGRectMake(30, 8, spineWidth - 30 - end, spineHeight - 16);
            _title.frame = CGRectMake(50, 8, spineWidth - 50 - end, spineHeight - 16);
            _picture.frame = CGRectMake(width - 10 - 45, (spineHeight - 40) / 2, 40, 40);
            _value.frame = CGRectMake(width - 60, 7, 50, 24);
            _caption.frame = CGRectMake(width - 60, 29, 50, 16);
            return;
        }
        default:
            break;
    }
    if (!_button.hidden) {
        _button.frame = CGRectMake(width - 52, (height - 44) / 2, 44, 44);
        right = width - 52;
        _value.frame = CGRectZero;
    } else {
        CGFloat valueWidth = MIN(ceil([_value sizeThatFits:CGSizeZero].width), width / 2);
        _value.frame = CGRectMake(right - valueWidth, 0, valueWidth, height);
        right -= valueWidth + 8;
    }
    _picture.frame = CGRectMake(16, (height - 36) / 2, 36, 36);
    CGFloat x = 62;
    BOOL hasDetail = _detail.text.length > 0;
    _title.frame = CGRectMake(x, hasDetail ? height / 2 - 20 : 0, right - x, hasDetail ? 21 : height);
    _detail.frame = CGRectMake(x, height / 2 + 1, right - x, 17);
    _line.frame = CGRectMake(16, height - 1, width - 16, 1);
    if (_row.kind == PLRowSong) _title.textColor = [_look isCurrent:_row] ? _look.palette.accent : _look.palette.ink;
}

@end

#pragma mark - Up next

/// The songs that follow, under the one that plays.
@interface PLUpNextList : UITableView <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, weak) PLTapeLook *look;
@property (nonatomic, strong) PLPage *page;
/// Called when the user moves the list up to see more of it, or pulls it down to have the cover back.
@property (nonatomic, copy) void (^onExpand)(BOOL expand);
@end

static const CGFloat UpNextRow = 44;

@implementation PLUpNextList {
    NSArray *_songs;
}

- (instancetype)initWithLook:(PLTapeLook *)look {
    self = [super initWithFrame:CGRectZero style:UITableViewStylePlain];
    _look = look;
    self.dataSource = self;
    self.delegate = self;
    self.rowHeight = UpNextRow;
    self.backgroundColor = [UIColor clearColor];
    self.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.indicatorStyle = look.palette.isLight ? UIScrollViewIndicatorStyleBlack : UIScrollViewIndicatorStyleWhite;
    [self addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(wasHeld:)]];
    return self;
}

- (void)setPage:(PLPage *)page {
    // Playing and pausing also come here. The list stays where the user moved it unless its songs changed.
    BOOL isSame = [[_songs valueForKey:@"songID"] isEqual:[[page.rows valueForKey:@"song"] valueForKey:@"songID"]];
    _page = page;
    _songs = [page.rows valueForKey:@"song"];
    if (isSame) return;
    [self reloadData];
    self.contentOffset = CGPointZero;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.page.rows.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    PLTapeCell *cell = [tableView dequeueReusableCellWithIdentifier:@"row"] ?: [[PLTapeCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"row"];
    [cell showRow:self.page.rows[(NSUInteger)indexPath.row] look:self.look];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    PLRow *row = self.page.rows[(NSUInteger)indexPath.row];
    if (row.action) row.action();
}

- (void)scrollViewWillEndDragging:(UIScrollView *)scrollView withVelocity:(CGPoint)velocity targetContentOffset:(inout CGPoint *)target {
    if (scrollView.contentOffset.y > 12) self.onExpand(YES);
    if (scrollView.contentOffset.y < -36) self.onExpand(NO);
}

- (void)wasHeld:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateBegan) return;
    NSIndexPath *path = [self indexPathForRowAtPoint:[recognizer locationInView:self]];
    PLRow *row = path ? self.page.rows[(NSUInteger)path.row] : nil;
    if (row.holdAction) row.holdAction();
}

@end

#pragma mark - The look

@interface PLTapeLook ()
@property (nonatomic, strong) UIView *bar;
@property (nonatomic, strong) UILabel *barTitle;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *barShuffle;
@property (nonatomic, strong) UIView *searchBox;
@property (nonatomic, strong) PLFilterBar *filters;
@property (nonatomic, strong) UIControl *mini;
@property (nonatomic, strong) UIView *miniStripe;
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
    UISwipeGestureRecognizer *swipe = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(closePlaying)];
    swipe.direction = UISwipeGestureRecognizerDirectionDown;
    [view addGestureRecognizer:swipe];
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
    self.miniTitle.frame = CGRectMake(20, 6, size.width - 20 - 20 - 94, 21);
    self.miniArtist.frame = CGRectMake(20, 28, size.width - 20 - 20 - 94, 17);
    self.miniPlay.frame = CGRectMake(size.width - 20 - 90, 4, 44, 44);
    self.miniNext.frame = CGRectMake(size.width - 20 - 46, 4, 44, 44);
    [self layoutPage];

    self.playing.frame = self.words.frame = self.view.bounds;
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

    static const CGFloat texts = 54, seekBar = 42, row = 40, small = 64;
    CGFloat y = statusBar + 44, full = size.width;
    BOOL hasCover = self.cover.image != nil;
    // The large picture leaves room for more than three of the next songs.
    CGFloat space = bottom - home - y - 6 - texts - seekBar - KeysHeight - row - 3.4 * UpNextRow;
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

    CGFloat x = self.isExpanded ? 16 + width + 12 : 16, textTop = self.isExpanded ? y + 5 : y + height + 6;
    self.songTitle.frame = CGRectMake(x, textTop, full - x - 104, 30);
    self.songArtist.frame = CGRectMake(x, textTop + 29, full - x - 104, 22);
    self.lyricsButton.frame = CGRectMake(full - 98, textTop + 4, 44, 44);
    self.heartButton.frame = CGRectMake(full - 54, textTop + 4, 44, 44);
    y = self.isExpanded ? y + small + 6 : textTop + texts;
    self.seekBar.frame = CGRectMake(16, y, full - 32, seekBar);
    y += seekBar;
    self.keys.frame = CGRectMake(0, y, full, KeysHeight);
    y += KeysHeight;
    self.upNextButton.frame = CGRectMake(20, y, full - 40, row);
    y += row;
    self.upNext.frame = CGRectMake(0, y, full, bottom - y);
    self.upNext.contentInset = UIEdgeInsetsMake(0, 0, home, 0);
}

- (void)toggleUpNext {
    [self expandUpNext:!self.isExpanded];
}

/// Everything glides to its new place on the same screen.
- (void)expandUpNext:(BOOL)expand {
    if (self.isExpanded == expand) return;
    self.isExpanded = expand;
    self.upNextButton.accessibilityLabel = expand ? @"Up next, show less" : @"Up next, show more";
    void (^move)(void) = ^{
        [self layoutPlaying];
        self.upNextButton.imageView.transform = expand ? CGAffineTransformMakeRotation(M_PI) : CGAffineTransformIdentity;
    };
    if (UIAccessibilityIsReduceMotionEnabled()) return move();
    [UIView animateWithDuration:0.45
                          delay:0
         usingSpringWithDamping:0.88
          initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:move
                     completion:nil];
}

/// Looks for the cover of the song, and shows the cassette until it is found.
- (void)showCover {
    PLSong *song = [PLPlayer shared].song;
    if ([song isEqual:self.coverSong] && (self.cover.image || !song)) return;
    BOOL isOther = ![song isEqual:self.coverSong];
    self.coverSong = song;
    if (isOther) self.cover.image = nil;
    __weak typeof(self) weakSelf = self;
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
        case PLRowNote: return HeightOfText(row.title, NoteFont(), self.view.bounds.size.width - 32) + 20;
    }
    return 50;
}

#pragma mark - Now playing and lyrics

- (void)openPlaying {
    self.host.screen = PLScreenNowPlaying;
}

- (void)closePlaying {
    [self expandUpNext:NO];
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
    if (view.hidden == !shown) return;
    CGAffineTransform below = CGAffineTransformMakeTranslation(0, self.view.bounds.size.height);
    view.hidden = NO;
    if (shown) view.transform = below;
    void (^move)(void) = ^{ view.transform = shown ? CGAffineTransformIdentity : below; };
    void (^done)(BOOL) = ^(BOOL finished) {
        // It may have been opened again meanwhile.
        BOOL isWanted = view == self.words ? self.host.screen == PLScreenLyrics : self.host.screen != PLScreenPage;
        view.hidden = !isWanted;
        view.transform = CGAffineTransformIdentity;
    };
    if (!animated || UIAccessibilityIsReduceMotionEnabled()) {
        move();
        return done(YES);
    }
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:move completion:done];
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
}

- (void)lyricsDidChange {
    [self.lyricsView showLines:self.host.lyrics note:self.host.lyricsNote];
    [self playerDidMove];
}

@end
