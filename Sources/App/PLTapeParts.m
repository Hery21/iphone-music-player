#import "PLTapeParts.h"

#import "PLPictures.h"
#import "PLPlayer.h"
#import "PLSong.h"

/// Fits a text into a width by lines.
CGFloat PLHeightOfText(NSString *text, UIFont *font, CGFloat width) {
    CGRect rect = [text boundingRectWithSize:CGSizeMake(width, CGFLOAT_MAX)
                                     options:NSStringDrawingUsesLineFragmentOrigin
                                  attributes:@{ NSFontAttributeName : font }
                                     context:nil];
    return ceil(rect.size.height);
}

UIFont *PLTapeNoteFont(void) {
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
    _title.font = isList ? PLHandFont(21) : isNote ? PLTapeNoteFont() : isChoice ? PLTapeFont(17, PLWeightSemiBold) : PLTapeFont(18, PLWeightSemiBold);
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


@interface PLUpNextList () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation PLUpNextList {
    /// The page changes its own rows, so the list keeps those that it shows.
    NSArray<PLRow *> *_rows;
}

- (instancetype)initWithLook:(PLTapeLook *)look {
    self = [super initWithFrame:CGRectZero style:UITableViewStylePlain];
    _look = look;
    self.dataSource = self;
    self.delegate = self;
    self.rowHeight = PLUpNextRow;
    self.alwaysBounceVertical = YES;
    self.backgroundColor = [UIColor clearColor];
    self.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.indicatorStyle = look.palette.isLight ? UIScrollViewIndicatorStyleBlack : UIScrollViewIndicatorStyleWhite;
    [self addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(wasHeld:)]];
    return self;
}

- (void)setPage:(PLPage *)page {
    // Playing and pausing also come here. The list stays where the user moved it unless its songs changed.
    BOOL isSame = _rows.count == page.rows.count;
    for (NSUInteger i = 0; isSame && i < _rows.count; i++) {
        // The note "Nothing comes after this song" has no song.
        PLSong *before = _rows[i].song, *now = page.rows[i].song;
        isSame = before ? [before isEqual:now] : !now;
    }
    _page = page;
    _rows = [page.rows copy];
    if (isSame) return;
    [self reloadData];
    self.contentOffset = CGPointZero;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)_rows.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    PLTapeCell *cell = [tableView dequeueReusableCellWithIdentifier:@"row"] ?: [[PLTapeCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"row"];
    [cell showRow:_rows[(NSUInteger)indexPath.row] look:self.look];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    PLRow *row = _rows[(NSUInteger)indexPath.row];
    if (row.action) row.action();
}

/// As soon as the user moves the list up, the player makes room for it.
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (scrollView.tracking && scrollView.contentOffset.y > 6) self.onExpand(YES);
}

- (void)scrollViewWillEndDragging:(UIScrollView *)scrollView withVelocity:(CGPoint)velocity targetContentOffset:(inout CGPoint *)target {
    if (scrollView.contentOffset.y < -30) self.onExpand(NO);
}

- (void)wasHeld:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateBegan) return;
    NSIndexPath *path = [self indexPathForRowAtPoint:[recognizer locationInView:self]];
    PLRow *row = path ? _rows[(NSUInteger)path.row] : nil;
    if (row.holdAction) row.holdAction();
}

@end

#pragma mark - Sheet

static const CGFloat SheetTitle = 54;

@interface PLTapeSheet () <UITableViewDataSource, UITableViewDelegate>
@end

@implementation PLTapeSheet {
    __weak PLTapeLook *_look;
    PLPage *_page;
    UIControl *_shade;
    UIView *_panel;
    UILabel *_title;
    UIButton *_close;
    UITableView *_table;
}

- (instancetype)initWithLook:(PLTapeLook *)look {
    self = [super initWithFrame:CGRectZero];
    _look = look;
    self.hidden = YES;
    _shade = [[UIControl alloc] init];
    _shade.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
    _shade.accessibilityLabel = @"Close";
    [_shade addTarget:look.host action:@selector(closeSheet) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_shade];
    _panel = [[UIView alloc] init];
    _panel.backgroundColor = look.palette.paper;
    _panel.layer.cornerRadius = 12;
    _panel.clipsToBounds = YES;
    [self addSubview:_panel];
    _title = PLLabel(PLTapeFont(21, PLWeightBold), look.palette.ink);
    [_panel addSubview:_title];
    _close = PLIconButton(@"down", 22, @"Close", look.host, @selector(closeSheet));
    _close.tintColor = look.palette.ink;
    [_panel addSubview:_close];
    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.dataSource = self;
    _table.delegate = self;
    _table.backgroundColor = [UIColor clearColor];
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.indicatorStyle = look.palette.isLight ? UIScrollViewIndicatorStyleBlack : UIScrollViewIndicatorStyleWhite;
    [_panel addSubview:_table];
    UISwipeGestureRecognizer *swipe = [[UISwipeGestureRecognizer alloc] initWithTarget:look.host action:@selector(closeSheet)];
    swipe.direction = UISwipeGestureRecognizerDirectionDown;
    [_panel addGestureRecognizer:swipe];
    self.accessibilityViewIsModal = YES;
    return self;
}

- (CGFloat)panelHeight {
    CGFloat rows = 0;
    for (PLRow *row in _page.rows) rows += [_look heightOfRow:row];
    return MIN(SheetTitle + rows + _look.bottomInset + 8, self.bounds.size.height * 0.72);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.bounds.size;
    CGFloat height = [self panelHeight];
    _shade.frame = self.bounds;
    // Its lower corners are below the screen. Bounds and center, because it may be moving.
    _panel.bounds = CGRectMake(0, 0, size.width, height + 12);
    _panel.center = CGPointMake(size.width / 2, size.height - height + (height + 12) / 2);
    _title.frame = CGRectMake(16, 4, size.width - 72, SheetTitle - 8);
    _close.frame = CGRectMake(size.width - 50, 5, 44, 44);
    _table.frame = CGRectMake(0, SheetTitle, size.width, height - SheetTitle);
    _table.contentInset = UIEdgeInsetsMake(0, 0, _look.bottomInset + 8, 0);
}

- (void)showPage:(PLPage *)page {
    BOOL wasOpen = _page != nil;
    if (!page && !wasOpen) return;
    _page = page;
    BOOL isStill = UIAccessibilityIsReduceMotionEnabled() || !self.window;
    if (page) {
        self.hidden = NO;
        _title.text = page.title;
        [_table reloadData];
        _table.contentOffset = CGPointZero;
        [self setNeedsLayout];
        [self layoutIfNeeded];
        if (wasOpen) return;
        _shade.alpha = 0;
        _panel.transform = CGAffineTransformMakeTranslation(0, _panel.bounds.size.height);
    }
    CGAffineTransform below = CGAffineTransformMakeTranslation(0, _panel.bounds.size.height);
    void (^move)(void) = ^{
        self->_shade.alpha = page ? 1 : 0;
        self->_panel.transform = page ? CGAffineTransformIdentity : below;
    };
    void (^done)(BOOL) = ^(BOOL finished) { self.hidden = self->_page == nil; };
    if (isStill) {
        move();
        return done(YES);
    }
    [UIView animateWithDuration:page ? 0.35 : 0.22
                          delay:0
         usingSpringWithDamping:page ? 0.9 : 1
          initialSpringVelocity:0
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:move
                     completion:done];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)_page.rows.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return [_look heightOfRow:_page.rows[(NSUInteger)indexPath.row]];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    PLTapeCell *cell = [tableView dequeueReusableCellWithIdentifier:@"row"] ?: [[PLTapeCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"row"];
    [cell showRow:_page.rows[(NSUInteger)indexPath.row] look:_look];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    PLRow *row = _page.rows[(NSUInteger)indexPath.row];
    if (row.action) row.action();
}

@end
