#import "PLCoverFlow.h"

#import "PLDrawing.h"
#import "PLMotion.h"
#import "PLPage.h"
#import "PLPictures.h"

/// How many covers are kept at each side of the middle, and the space for the names below.
static const NSInteger Sides = 6;
static const CGFloat NamesHeight = 46;

/// A cover, and its reflection on the ground.
@interface PLCoverView : UIView
@property (nonatomic, strong) UIImage *image;
@end

@implementation PLCoverView {
    CALayer *_front, *_reflection;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.userInteractionEnabled = NO;
    _front = [CALayer layer];
    _reflection = [CALayer layer];
    _reflection.transform = CATransform3DMakeScale(1, -1, 1);
    for (CALayer *layer in @[ _front, _reflection ]) {
        layer.contentsGravity = kCAGravityResizeAspectFill;
        layer.masksToBounds = YES;
        // Smooth edges although the cover is turned.
        layer.allowsEdgeAntialiasing = YES;
        [self.layer addSublayer:layer];
    }
    return self;
}

- (void)setImage:(UIImage *)image {
    _image = image;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _front.contents = _reflection.contents = (id)image.CGImage;
    [CATransaction commit];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.bounds.size;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _front.frame = self.bounds;
    _reflection.bounds = self.bounds;
    _reflection.position = CGPointMake(size.width / 2, size.height * 1.5 + 1);
    [CATransaction commit];
}

@end

@interface PLCoverFlow () <UIScrollViewDelegate>
@end

@implementation PLCoverFlow {
    PLPalette *_palette;
    NSArray<PLRow *> *_rows;
    UIView *_stage;
    /// Darkens the reflections down to the ground's colour.
    CAGradientLayer *_ground;
    /// Has nothing in it: only the user's finger and its momentum come from here.
    UIScrollView *_scroller;
    UILabel *_title, *_detail;
    NSMutableDictionary<NSNumber *, PLCoverView *> *_covers;
    NSMutableArray<PLCoverView *> *_unused;
    NSInteger _selected;
    CGSize _shownSize;
}

- (instancetype)initWithPalette:(PLPalette *)palette color:(UIColor *)color {
    self = [super initWithFrame:CGRectZero];
    _palette = palette;
    _covers = [NSMutableDictionary dictionary];
    _unused = [NSMutableArray array];
    self.clipsToBounds = YES;
    self.backgroundColor = color;
    _stage = [[UIView alloc] init];
    [self addSubview:_stage];
    _ground = [CAGradientLayer layer];
    _ground.colors = @[ (id)[color colorWithAlphaComponent:0.62].CGColor, (id)color.CGColor ];
    // In front of all covers, which stand at different depths.
    _ground.zPosition = 2000;
    [self.layer addSublayer:_ground];
    _title = PLLabel([palette fontOfSize:17 weight:PLWeightBold], palette.ink);
    _detail = PLLabel([palette fontOfSize:14 weight:PLWeightMedium], palette.dim);
    for (UILabel *label in @[ _title, _detail ]) {
        label.textAlignment = NSTextAlignmentCenter;
        label.layer.zPosition = 2001;
        [self addSubview:label];
    }
    _scroller = [[UIScrollView alloc] init];
    _scroller.delegate = self;
    _scroller.showsHorizontalScrollIndicator = NO;
    _scroller.alwaysBounceHorizontal = YES;
    _scroller.scrollsToTop = NO;
    _scroller.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _scroller.layer.zPosition = 2002;
    [_scroller addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(wasTapped:)]];
    [self addSubview:_scroller];
    self.isAccessibilityElement = YES;
    self.accessibilityTraits = UIAccessibilityTraitAdjustable;
    return self;
}

#pragma mark - Sizes

- (CGFloat)coverSize {
    CGSize size = self.bounds.size;
    // Below the cover: some of its reflection, and the names.
    return MAX(40, floor(MIN(size.width * 0.56, (size.height - NamesHeight - 12) / 1.2)));
}

/// How far a finger moves for one cover.
- (CGFloat)step {
    return [self coverSize] * 0.6;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.bounds.size;
    if (size.width <= 0 || CGSizeEqualToSize(size, _shownSize)) return;
    _shownSize = size;
    CGFloat cover = [self coverSize], used = cover * 1.2 + NamesHeight, top = MAX(8, round((size.height - used) / 2));
    _stage.frame = CGRectMake(0, top, size.width, cover);
    CATransform3D view = CATransform3DIdentity;
    view.m34 = -1 / (cover * 3.2);
    _stage.layer.sublayerTransform = view;
    _title.frame = CGRectMake(12, top + cover * 1.2, size.width - 24, 24);
    _detail.frame = CGRectMake(12, top + cover * 1.2 + 23, size.width - 24, 19);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _ground.frame = CGRectMake(0, top + cover + 1, size.width, size.height - top - cover);
    _ground.endPoint = CGPointMake(0.5, MIN(1, cover * 0.2 / MAX(1, _ground.bounds.size.height)));
    [CATransaction commit];
    _scroller.frame = self.bounds;
    [self clear];
    [self goTo:_selected];
}

/// All pictures are made anew, in the size that is needed now.
- (void)clear {
    for (PLCoverView *view in _covers.allValues) [view removeFromSuperview];
    [_covers removeAllObjects];
    [_unused removeAllObjects];
}

- (void)goTo:(NSInteger)index {
    CGFloat width = _scroller.bounds.size.width;
    if (width <= 0) return;
    _scroller.contentSize = CGSizeMake(width + MAX(0, (NSInteger)_rows.count - 1) * [self step], _scroller.bounds.size.height);
    [_scroller setContentOffset:CGPointMake(index * [self step], 0) animated:NO];
    [self place];
    [self showNames];
}

#pragma mark - What it shows

- (void)showRows:(NSArray<PLRow *> *)rows selected:(NSInteger)selected {
    selected = MIN(MAX(selected, 0), MAX(0, (NSInteger)rows.count - 1));
    BOOL isSame = [[_rows valueForKey:@"title"] isEqual:[rows valueForKey:@"title"]];
    _rows = [rows copy];
    // Playing and pausing also come here, and must not stop the user's finger.
    if (isSame && selected == _selected) return;
    _selected = selected;
    if (!isSame) [self clear];
    [self goTo:selected];
}

- (void)moveTo:(NSInteger)index {
    if (!_rows.count) return;
    _selected = MIN(MAX(index, 0), (NSInteger)_rows.count - 1);
    [self showNames];
    [_scroller setContentOffset:CGPointMake(_selected * [self step], 0) animated:!UIAccessibilityIsReduceMotionEnabled()];
}

- (void)showNames {
    PLRow *row = _selected < (NSInteger)_rows.count ? _rows[(NSUInteger)_selected] : nil;
    _title.text = row.title;
    _detail.text = row.detail;
    self.accessibilityLabel = row.detail ? [NSString stringWithFormat:@"%@, %@", row.title, row.detail] : row.title;
}

- (PLCoverView *)coverAt:(NSInteger)index {
    PLCoverView *view = _covers[@(index)];
    if (view) return view;
    view = _unused.lastObject ?: [[PLCoverView alloc] init];
    if (_unused.count) [_unused removeLastObject];
    CGFloat size = [self coverSize];
    view.bounds = CGRectMake(0, 0, size, size);
    PLRow *row = _rows[(NSUInteger)index];
    view.image = PLSunset(row.colors, 148);
    _covers[@(index)] = view;
    [_stage addSubview:view];
    __weak typeof(self) weakSelf = self;
    PLLoadCover(row.song, size, ^(UIImage *image) {
        typeof(self) flow = weakSelf;
        // The view may show another album by now.
        if (image && flow && flow->_covers[@(index)] == view) view.image = image;
    });
    return view;
}

/// Puts the covers around the middle in their places.
- (void)place {
    if (!_rows.count || [self step] <= 0) return;
    CGFloat size = [self coverSize];
    double position = _scroller.contentOffset.x / [self step];
    NSInteger middle = (NSInteger)lround(position);
    NSInteger first = MAX(0, middle - Sides), last = MIN((NSInteger)_rows.count - 1, middle + Sides);
    for (NSNumber *index in _covers.allKeys) {
        if (index.integerValue >= first && index.integerValue <= last) continue;
        [_covers[index] removeFromSuperview];
        [_unused addObject:_covers[index]];
        [_covers removeObjectForKey:index];
    }
    CGPoint centre = CGPointMake(_stage.bounds.size.width / 2, size / 2);
    for (NSInteger i = first; i <= last; i++) {
        PLCoverView *view = [self coverAt:i];
        PLCoverPlace place = PLPlaceOfCover(i - position);
        view.center = centre;
        CATransform3D transform = CATransform3DMakeTranslation(place.x * size, 0, place.depth * size - fabs(i - position));
        view.layer.transform = CATransform3DRotate(transform, place.angle, 0, 1, 0);
    }
}

#pragma mark - The finger

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    [self place];
    // While it glides after the wheel, the wheel already knows where it goes.
    if (!scrollView.tracking && !scrollView.decelerating) return;
    NSInteger index = MIN(MAX((NSInteger)lround(scrollView.contentOffset.x / [self step]), 0), MAX(0, (NSInteger)_rows.count - 1));
    if (index == _selected) return;
    _selected = index;
    [self showNames];
    if (self.onSelect) self.onSelect(index);
}

/// Stops with a cover in the middle.
- (void)scrollViewWillEndDragging:(UIScrollView *)scrollView withVelocity:(CGPoint)velocity targetContentOffset:(inout CGPoint *)target {
    target->x = round(target->x / [self step]) * [self step];
}

- (void)wasTapped:(UITapGestureRecognizer *)recognizer {
    if (!_rows.count) return;
    CGFloat size = [self coverSize], x = [recognizer locationInView:self].x - self.bounds.size.width / 2;
    if (fabs(x) <= size / 2) {
        if (self.onPick) self.onPick(_selected);
        return;
    }
    [self moveBy:x > 0 ? 1 : -1];
}

- (void)moveBy:(NSInteger)change {
    [self moveTo:_selected + change];
    if (self.onSelect) self.onSelect(_selected);
}

#pragma mark - VoiceOver

- (void)accessibilityIncrement {
    [self moveBy:1];
}

- (void)accessibilityDecrement {
    [self moveBy:-1];
}

- (BOOL)accessibilityActivate {
    if (self.onPick && _rows.count) self.onPick(_selected);
    return YES;
}

@end
