#import "PLDrawing.h"

#import "PLLyrics.h"
#import "PLMotion.h"
#import "PLPlayer.h"
#import "PLText.h"

UIColor *PLHex(uint32_t rgb) {
    return [UIColor colorWithRed:(rgb >> 16) / 255.0 green:(rgb >> 8 & 255) / 255.0 blue:(rgb & 255) / 255.0 alpha:1];
}

/// From top to bottom, to be stretched sideways.
static UIImage *PLGradient(NSArray<UIColor *> *colors, CGFloat height);

@interface PLPalette ()
/// Nil for the phone's own typeface.
@property (nonatomic, copy) NSString *family;
@end

static UIFont *Font(NSString *family, CGFloat size, PLWeight weight) {
    static NSString *const names[] = { @"Medium", @"SemiBold", @"Bold" };
    static const NSInteger systemWeights = 3;
    UIFont *font = family ? [UIFont fontWithName:[NSString stringWithFormat:@"%@-%@", family, names[weight % systemWeights]] size:size] : nil;
    UIFontWeight weights[] = { UIFontWeightMedium, UIFontWeightSemibold, UIFontWeightBold };
    return font ?: [UIFont systemFontOfSize:size weight:weights[weight % systemWeights]];
}

@implementation PLPalette

- (UIFont *)fontOfSize:(CGFloat)size weight:(PLWeight)weight {
    return Font(self.family, size, weight);
}

+ (PLPalette *)tape:(BOOL)isLight {
    PLPalette *palette = [[PLPalette alloc] init];
    palette.isLight = isLight;
    palette.background = PLHex(isLight ? 0xf3f5fb : 0x1d1a2b);
    palette.ink = PLHex(isLight ? 0x221c38 : 0xf6f1ff);
    palette.dim = PLHex(isLight ? 0x5d5578 : 0xb3a9cf);
    palette.line = PLHex(isLight ? 0xd3d5e6 : 0x37304f);
    palette.accent = PLHex(isLight ? 0xc2410c : 0xff9f5a);
    palette.accentInk = PLHex(isLight ? 0xffffff : 0x2b1405);
    palette.key = PLHex(isLight ? 0xffffff : 0x3b3356);
    palette.edge = PLHex(isLight ? 0xb5b8cf : 0x110f1b);
    palette.paper = PLHex(isLight ? 0xffffff : 0x2a2540);
    palette.marker = PLHex(isLight ? 0xffe0a3 : 0x6b3550);
    palette.chip = palette.key;
    palette.family = @"BarlowCondensed";
    return palette;
}

+ (PLPalette *)wheel:(BOOL)isLight {
    PLPalette *palette = [[PLPalette alloc] init];
    palette.isLight = isLight;
    palette.background = PLHex(isLight ? 0xffffff : 0x1b2f63);
    palette.ink = PLHex(isLight ? 0x10204a : 0xffffff);
    palette.dim = PLHex(isLight ? 0x4a5d92 : 0xa9b9e3);
    palette.line = PLHex(isLight ? 0xc9d8f6 : 0x22315f);
    palette.accent = PLHex(isLight ? 0x1f55d6 : 0xffd23f);
    palette.accentInk = PLHex(isLight ? 0xffffff : 0x1a2140);
    palette.key = PLHex(isLight ? 0xdbe7fd : 0x2b4487);
    palette.edge = PLHex(isLight ? 0xb9caec : 0x0a122b);
    palette.paper = PLHex(isLight ? 0xe9f1fe : 0x0d1836);
    palette.marker = [UIColor clearColor];
    palette.wheelInk = isLight ? PLHex(0x1b3f9e) : [UIColor whiteColor];
    palette.hub = palette.accent;
    palette.chip = palette.key;
    palette.family = @"Archivo";
    return palette;
}

+ (PLPalette *)classic:(BOOL)isLight {
    PLPalette *palette = [[PLPalette alloc] init];
    palette.isLight = isLight;
    palette.background = PLHex(isLight ? 0xc9cbd0 : 0x000000);
    palette.ink = PLHex(isLight ? 0x000000 : 0xffffff);
    palette.dim = PLHex(isLight ? 0x5c5c61 : 0xa5a5ab);
    palette.line = PLHex(isLight ? 0xd8dade : 0x36363a);
    palette.accent = PLHex(isLight ? 0x1f62c4 : 0x4a90e2);
    palette.accentInk = [UIColor whiteColor];
    palette.key = PLHex(isLight ? 0xe1e3e7 : 0x000000);
    palette.edge = PLHex(0x000000);
    palette.paper = PLHex(isLight ? 0xffffff : 0x000000);
    palette.marker = [UIColor clearColor];
    palette.wheelInk = PLHex(isLight ? 0x65676d : 0xc9c9cd);
    palette.hub = PLHex(isLight ? 0xf6f6f8 : 0x2c2c2e);
    palette.chip = palette.line;
    palette.selection = PLGradient(@[ PLHex(0x5fcdf5), PLHex(0x2f74cc), PLHex(0x2a66bd) ], 40);
    return palette;
}

@end

UIFont *PLTapeFont(CGFloat size, PLWeight weight) {
    return Font(@"BarlowCondensed", size, weight);
}

UIFont *PLHandFont(CGFloat size) {
    return [UIFont fontWithName:@"PatrickHand-Regular" size:size] ?: [UIFont systemFontOfSize:size];
}

#pragma mark - Icons

/// Drawn on 24 x 24 points. M, L, Q, C and Z are as in SVG, with absolute places; O is a circle, R a rounded
/// rectangle, and F at the beginning means filled.
static NSDictionary<NSString *, NSString *> *IconPaths(void) {
    static NSDictionary *paths;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *repeat = @"M 4 11 L 4 8 Q 4 6 6 6 L 20 6 M 17 3 L 20 6 L 17 9 M 20 13 L 20 16 Q 20 18 18 18 L 4 18 M 7 21 L 4 18 L 7 15";
        NSString *heart = @"M 12 20 C 12 20 3 14.5 3 8.7 C 3 4.2 9 2.5 12 6.5 C 15 2.5 21 4.2 21 8.7 C 21 14.5 12 20 12 20 Z";
        paths = @{
            @"songs" : @"M 9 18 L 9 5 L 20 3 L 20 16 O 6 18 3 O 17 16 3",
            @"lists" : @"R 2 5 20 14 2 O 8 12 2.4 O 16 12 2.4 M 8 19 L 9.5 16 L 14.5 16 L 16 19",
            @"search" : @"O 10.5 10.5 6.5 M 15.5 15.5 L 21 21",
            @"gear" : @"O 12 12 3.2 M 12 2.5 L 12 5.5 M 12 18.5 L 12 21.5 M 2.5 12 L 5.5 12 M 18.5 12 L 21.5 12 M 5.3 5.3 L 7.4 7.4 "
                      @"M 16.6 16.6 L 18.7 18.7 M 18.7 5.3 L 16.6 7.4 M 7.4 16.6 L 5.3 18.7",
            @"pause" : @"F M 6 5 L 10 5 L 10 19 L 6 19 Z M 14 5 L 18 5 L 18 19 L 14 19 Z",
            @"play" : @"F M 7 4 L 20 12 L 7 20 Z",
            @"previous" : @"F M 20 5 L 10 12 L 20 19 Z M 4 5 L 7 5 L 7 19 L 4 19 Z",
            @"next" : @"F M 4 5 L 14 12 L 4 19 Z M 17 5 L 20 5 L 20 19 L 17 19 Z",
            @"skipBack" : @"F M 2 6 L 4.5 6 L 4.5 18 L 2 18 Z M 13 6 L 5 12 L 13 18 Z M 22 6 L 14 12 L 22 18 Z",
            @"skipForward" : @"F M 22 6 L 19.5 6 L 19.5 18 L 22 18 Z M 11 6 L 19 12 L 11 18 Z M 2 6 L 10 12 L 2 18 Z",
            @"playPause" : @"F M 2 6 L 11 12 L 2 18 Z M 13.5 6 L 16.5 6 L 16.5 18 L 13.5 18 Z M 19 6 L 22 6 L 22 18 L 19 18 Z",
            @"forward" : @"M 9 5 L 16 12 L 9 19",
            @"shuffle" : @"M 3 6 L 7 6 L 17 18 L 21 18 M 3 18 L 7 18 L 10 14.4 M 14 9.6 L 17 6 L 21 6 M 18 3 L 21 6 L 18 9 M 18 15 L 21 18 L 18 21",
            @"repeat" : repeat,
            @"repeatOne" : [repeat stringByAppendingString:@" M 10.8 10.4 L 12.4 9.6 L 12.4 14.4"],
            @"lyrics" : @"M 4 5 L 20 5 L 20 16 L 11 16 L 7 20 L 7 16 L 4 16 Z M 8 9 L 16 9 M 8 12.5 L 13 12.5",
            @"queue" : @"M 3 6 L 21 6 M 3 12 L 15 12 M 3 18 L 11 18 M 17 14 L 22 17 L 17 20 Z",
            @"down" : @"M 5 9 L 12 16 L 19 9",
            @"up" : @"M 5 15 L 12 8 L 19 15",
            @"back" : @"M 15 5 L 8 12 L 15 19",
            @"save" : @"M 12 4 L 12 15 M 7 11 L 12 16 L 17 11 M 5 20 L 19 20",
            @"check" : @"M 5 12.5 L 9.5 17 L 19 7.5",
            @"heart" : heart,
            @"heartFull" : [@"F " stringByAppendingString:heart],
            @"plus" : @"M 12 5 L 12 19 M 5 12 L 19 12",
            @"close" : @"M 6 6 L 18 18 M 18 6 L 6 18",
            @"clock" : @"O 12 12 8.5 M 12 7 L 12 12 L 15.5 14",
            @"trash" : @"M 4 7 L 20 7 M 9 7 L 9 4 L 15 4 L 15 7 M 6.5 7 L 7.5 20 L 16.5 20 L 17.5 7",
            @"link" : @"R 2.5 8.5 11 7 3.5 R 10.5 8.5 11 7 3.5",
            @"pen" : @"M 4 20 L 5 16 L 16 5 L 19 8 L 8 19 Z",
            @"person" : @"O 12 8 4 M 4 20 Q 4 14.5 12 14.5 Q 20 14.5 20 20",
            @"key" : @"O 7.5 12 4 M 11.5 12 L 21 12 M 21 12 L 21 15.5 M 17 12 L 17 15",
            @"help" : @"O 12 12 9 M 9.5 9.5 Q 9.5 7 12 7 Q 14.5 7 14.5 9.5 Q 14.5 11.5 12 12.5 L 12 14 M 12 17 L 12 17.2",
            @"share" : @"M 12 15 L 12 3 M 8 7 L 12 3 L 16 7 M 6 11 L 5 11 L 5 21 L 19 21 L 19 11 L 18 11",
            @"faders" : @"M 6 4 L 6 9 M 6 13 L 6 20 M 12 4 L 12 13 M 12 17 L 12 20 M 18 4 L 18 7 M 18 11 L 18 20 M 3.5 11 L 8.5 11 M 9.5 15 L 14.5 15 M 15.5 9 L 20.5 9",
            @"look" : @"R 3 4 18 16 2 O 8.5 12 2.2 O 15.5 12 2.2",
        };
    });
    return paths;
}

static UIBezierPath *PathOfText(NSString *text, BOOL *filled) {
    UIBezierPath *path = [UIBezierPath bezierPath];
    NSArray<NSString *> *parts = [text componentsSeparatedByString:@" "];
    __block NSUInteger at = 0;
    double (^number)(void) = ^double { return at < parts.count ? parts[at++].doubleValue : 0; };
    CGPoint (^point)(void) = ^CGPoint {
        double x = number();
        return CGPointMake(x, number());
    };
    while (at < parts.count) {
        NSString *command = parts[at++];
        if ([command isEqualToString:@"F"]) {
            *filled = YES;
        } else if ([command isEqualToString:@"M"]) {
            [path moveToPoint:point()];
        } else if ([command isEqualToString:@"L"]) {
            [path addLineToPoint:point()];
        } else if ([command isEqualToString:@"Q"]) {
            CGPoint control = point();
            [path addQuadCurveToPoint:point() controlPoint:control];
        } else if ([command isEqualToString:@"C"]) {
            CGPoint first = point(), second = point();
            [path addCurveToPoint:point() controlPoint1:first controlPoint2:second];
        } else if ([command isEqualToString:@"Z"]) {
            [path closePath];
        } else if ([command isEqualToString:@"O"]) {
            CGPoint center = point();
            double radius = number();
            [path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(center.x - radius, center.y - radius, 2 * radius, 2 * radius)]];
        } else if ([command isEqualToString:@"R"]) {
            CGPoint origin = point(), size = point();
            [path appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(origin.x, origin.y, size.x, size.y) cornerRadius:number()]];
        }
    }
    return path;
}

static UIImage *Draw(CGSize size, BOOL opaque, void (^draw)(CGContextRef context)) {
    UIGraphicsBeginImageContextWithOptions(size, opaque, 0);
    draw(UIGraphicsGetCurrentContext());
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

static UIImage *PLGradient(NSArray<UIColor *> *colors, CGFloat height) {
    UIImage *image = Draw(CGSizeMake(4, height), YES, ^(CGContextRef context) {
        NSMutableArray *parts = [NSMutableArray array];
        for (UIColor *color in colors) [parts addObject:(id)color.CGColor];
        CGGradientRef gradient = CGGradientCreateWithColors(NULL, (__bridge CFArrayRef)parts, NULL);
        CGContextDrawLinearGradient(context, gradient, CGPointZero, CGPointMake(0, height), 0);
        CGGradientRelease(gradient);
    });
    return [image resizableImageWithCapInsets:UIEdgeInsetsZero resizingMode:UIImageResizingModeStretch];
}

UIImage *PLIcon(NSString *name, CGFloat size) {
    static NSMutableDictionary<NSString *, UIImage *> *known;
    if (!known) known = [NSMutableDictionary dictionary];
    NSString *key = [NSString stringWithFormat:@"%@ %.1f", name, size];
    if (known[key]) return known[key];
    UIImage *image = Draw(CGSizeMake(size, size), NO, ^(CGContextRef context) {
        CGContextScaleCTM(context, size / 24, size / 24);
        BOOL filled = NO;
        UIBezierPath *path = PathOfText(IconPaths()[name] ?: @"", &filled);
        path.lineWidth = 2;
        path.lineCapStyle = kCGLineCapRound;
        path.lineJoinStyle = kCGLineJoinRound;
        [[UIColor blackColor] set];
        if (filled) [path fill];
        if (!filled) [path stroke];
    });
    known[key] = [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    return known[key];
}

NSArray<UIColor *> *PLTapeColors(NSUInteger number) {
    static const uint32_t colors[][3] = {
        { 0xf2684a, 0xffd166, 0x2b1d4e }, { 0x2f9fd0, 0xe8f7ff, 0x0f2f57 }, { 0xffd166, 0xf2684a, 0x3b2205 },
        { 0x4fb286, 0xfff3c9, 0x0d3a2b }, { 0xe889b5, 0xfff0f6, 0x4d1435 }, { 0x8f7bea, 0xffe08a, 0x1f1450 },
    };
    const uint32_t *chosen = colors[number % 6];
    return @[ PLHex(chosen[0]), PLHex(chosen[1]), PLHex(chosen[2]) ];
}

UIImage *PLStripes(NSUInteger number, CGFloat size) {
    static NSCache *known;
    if (!known) known = [[NSCache alloc] init];
    NSString *key = [NSString stringWithFormat:@"%lu %.0f", (unsigned long)number % 6, size];
    if ([known objectForKey:key]) return [known objectForKey:key];
    UIImage *image = Draw(CGSizeMake(size, size), YES, ^(CGContextRef context) {
        NSArray<UIColor *> *colors = PLTapeColors(number);
        [colors[0] setFill];
        UIRectFill(CGRectMake(0, 0, size, size));
        [colors[1] setFill];
        UIRectFill(CGRectMake(0, round(size * 0.34), size, size));
        [colors[2] setFill];
        UIRectFill(CGRectMake(0, round(size * 0.6), size, size));
    });
    [known setObject:image forKey:key];
    return image;
}

UIImage *PLSunset(NSUInteger number, CGFloat size) {
    static NSCache *known;
    if (!known) known = [[NSCache alloc] init];
    NSString *key = [NSString stringWithFormat:@"%lu %.0f", (unsigned long)number % 4, size];
    if ([known objectForKey:key]) return [known objectForKey:key];
    static const uint32_t colors[][3] = {
        { 0xf2684a, 0xffd23f, 0xfff3d6 }, { 0x7ec8e3, 0x1f55d6, 0xffffff }, { 0xf7b7cf, 0xa3245c, 0xfff0f5 }, { 0xb9e3c6, 0x1b6b50, 0xfffbe6 },
    };
    const uint32_t *chosen = colors[number % 4];
    UIImage *image = Draw(CGSizeMake(size, size), YES, ^(CGContextRef context) {
        CGContextScaleCTM(context, size / 100, size / 100);
        [PLHex(chosen[0]) setFill];
        UIRectFill(CGRectMake(0, 0, 100, 100));
        [PLHex(chosen[1]) setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(35, 15, 54, 54)] fill];
        for (int wave = 0; wave < 2; wave++) {
            CGFloat y = wave ? 84 : 70, height = wave ? 14 : 16;
            UIBezierPath *path = [UIBezierPath bezierPath];
            [path moveToPoint:CGPointMake(0, y)];
            [path addQuadCurveToPoint:CGPointMake(50, y) controlPoint:CGPointMake(25, y - height)];
            [path addQuadCurveToPoint:CGPointMake(100, y) controlPoint:CGPointMake(75, y + height)];
            [path addLineToPoint:CGPointMake(100, 100)];
            [path addLineToPoint:CGPointMake(0, 100)];
            [PLHex(chosen[wave ? 1 : 2]) setFill];
            [path fill];
        }
    });
    [known setObject:image forKey:key];
    return image;
}

UILabel *PLLabel(UIFont *font, UIColor *color) {
    UILabel *label = [[UILabel alloc] init];
    label.font = font;
    label.textColor = color;
    return label;
}

UIButton *PLIconButton(NSString *icon, CGFloat size, NSString *label, id target, SEL action) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.adjustsImageWhenHighlighted = YES;
    [button setImage:PLIcon(icon, size) forState:UIControlStateNormal];
    button.accessibilityLabel = label;
    button.frame = CGRectMake(0, 0, 44, 44);
    [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

#pragma mark - Seek bar

@interface PLSeekBar ()
@property (nonatomic, strong) UIView *track;
@property (nonatomic, strong) UIView *filled;
@property (nonatomic, strong) UIView *knob;
@property (nonatomic, strong) UILabel *before;
@property (nonatomic, strong) UILabel *total;
@property (nonatomic, strong) UILabel *quality;
@property (nonatomic) double fraction;
@end

@implementation PLSeekBar

- (instancetype)initWithPalette:(PLPalette *)palette font:(UIFont *)font {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    UIView * (^bar)(UIColor *) = ^UIView *(UIColor *color) {
        UIView *view = [[UIView alloc] init];
        view.backgroundColor = color;
        view.userInteractionEnabled = NO;
        [self addSubview:view];
        return view;
    };
    _track = bar(palette.line);
    _filled = bar(palette.accent);
    _knob = bar(palette.accent);
    _track.layer.cornerRadius = _filled.layer.cornerRadius = 4;
    _knob.layer.cornerRadius = 8;
    _before = PLLabel(font, palette.dim);
    _total = PLLabel(font, palette.dim);
    _total.textAlignment = NSTextAlignmentRight;
    [self addSubview:_before];
    [self addSubview:_total];
    _quality = PLLabel(font, palette.dim);
    _quality.textAlignment = NSTextAlignmentCenter;
    _quality.adjustsFontSizeToFitWidth = YES;
    _quality.minimumScaleFactor = 0.7;
    [self addSubview:_quality];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = @"Position";
    self.accessibilityTraits = UIAccessibilityTraitAdjustable;
    [self update];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width, x = round(width * self.fraction);
    self.track.frame = CGRectMake(0, 11, width, 8);
    self.filled.frame = CGRectMake(0, 11, MAX(8, x), 8);
    self.knob.frame = CGRectMake(MIN(MAX(0, x - 8), width - 16), 7, 16, 16);
    self.before.frame = CGRectMake(0, 24, width / 2, 18);
    self.total.frame = CGRectMake(width / 2, 24, width / 2, 18);
    // Between the times, whose widths differ, but in the middle.
    CGFloat times = ceil(MAX([self.before sizeThatFits:CGSizeZero].width, [self.total sizeThatFits:CGSizeZero].width)) + 8;
    self.quality.frame = CGRectMake(times, 24, MAX(0, width - 2 * times), 18);
}

- (void)showFraction:(double)fraction {
    double duration = [PLPlayer shared].duration;
    self.fraction = MIN(MAX(fraction, 0), 1);
    self.before.text = PLTimeText(self.fraction * duration);
    self.total.text = duration > 0 ? PLTimeText(duration) : @"";
    self.accessibilityValue = self.before.text;
    [self setNeedsLayout];
}

- (void)update {
    PLPlayer *player = [PLPlayer shared];
    self.quality.text = player.quality;
    self.accessibilityHint = player.quality;
    if (!self.tracking) [self showFraction:player.duration > 0 ? player.position / player.duration : 0];
}

- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    return [self continueTrackingWithTouch:touch withEvent:event];
}

- (BOOL)continueTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self showFraction:[touch locationInView:self].x / MAX(1, self.bounds.size.width)];
    return [PLPlayer shared].duration > 0;
}

- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [[PLPlayer shared] seekTo:self.fraction * [PLPlayer shared].duration];
}

- (void)accessibilityIncrement {
    [[PLPlayer shared] seekTo:[PLPlayer shared].position + 15];
}

- (void)accessibilityDecrement {
    [[PLPlayer shared] seekTo:[PLPlayer shared].position - 15];
}

@end

#pragma mark - Cassette

// Drawn on 300 x 192 points and scaled to the view.
static const CGFloat CassetteWidth = 300;
static const CGFloat HubRadius = 17, FullRadius = 46;

@interface PLCassette ()
@property (nonatomic, strong) CALayer *pane;
@property (nonatomic, copy) NSArray<CAShapeLayer *> *reels;
@property (nonatomic, copy) NSArray<CALayer *> *hubs;
@end

@implementation PLCassette

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.opaque = NO;
    self.contentMode = UIViewContentModeRedraw;
    self.userInteractionEnabled = NO;
    _pane = [CALayer layer];
    _pane.masksToBounds = YES;
    _pane.backgroundColor = PLHex(0xcfc8dc).CGColor;
    [self.layer addSublayer:_pane];
    UIImage *hub = Draw(CGSizeMake(34, 34), NO, ^(CGContextRef context) {
        CGContextTranslateCTM(context, 17, 17);
        [PLHex(0xf4f4f2) setFill];
        CGContextFillEllipseInRect(context, CGRectMake(-17, -17, 34, 34));
        [PLHex(0x3a3550) setFill];
        CGContextFillEllipseInRect(context, CGRectMake(-13, -13, 26, 26));
        [PLHex(0xf4f4f2) setFill];
        for (int i = 0; i < 6; i++) {
            CGContextFillRect(context, CGRectMake(-2.6, -14, 5.2, 7));
            CGContextRotateCTM(context, M_PI / 3);
        }
    });
    NSMutableArray *reels = [NSMutableArray array], *hubs = [NSMutableArray array];
    for (int i = 0; i < 2; i++) {
        CAShapeLayer *reel = [CAShapeLayer layer];
        reel.fillColor = PLHex(0x241a14).CGColor;
        [_pane addSublayer:reel];
        [reels addObject:reel];
    }
    for (int i = 0; i < 2; i++) {
        CALayer *layer = [CALayer layer];
        layer.contents = (__bridge id)hub.CGImage;
        [_pane addSublayer:layer];
        [hubs addObject:layer];
    }
    _reels = reels;
    _hubs = hubs;
    // iOS drops animations when the app leaves the screen.
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(turn) name:UIApplicationWillEnterForegroundNotification object:nil];
    return self;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self turn];
}

- (void)setColors:(NSUInteger)colors {
    _colors = colors;
    [self setNeedsDisplay];
}

- (void)setTitle:(NSString *)title {
    _title = [title copy];
    [self setNeedsDisplay];
}

- (void)setSide:(NSString *)side {
    _side = [side copy];
    [self setNeedsDisplay];
}

- (void)setProgress:(double)progress {
    // Half a point is not worth drawing again.
    if (fabs(progress - _progress) < 0.002) return;
    _progress = progress;
    [self windReels];
}

- (void)setIsTurning:(BOOL)isTurning {
    if (_isTurning == isTurning) return;
    _isTurning = isTurning;
    [self turn];
}

- (void)turn {
    for (CALayer *hub in self.hubs) {
        if (!self.isTurning || !self.window) {
            // Stops where it is.
            if ([hub animationForKey:@"turn"]) hub.transform = hub.presentationLayer.transform;
            [hub removeAnimationForKey:@"turn"];
            continue;
        }
        if ([hub animationForKey:@"turn"]) continue;
        CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
        double angle = [[hub valueForKeyPath:@"transform.rotation.z"] doubleValue];
        animation.fromValue = @(angle);
        animation.toValue = @(angle - 2 * M_PI); // The tape goes from the left reel to the right one.
        animation.duration = 4;
        animation.repeatCount = HUGE_VALF;
        [hub addAnimation:animation forKey:@"turn"];
    }
}

- (void)windReels {
    CGFloat scale = self.bounds.size.width / CassetteWidth;
    CGPoint centers[] = { { 30, 21 }, { 146, 21 } };
    double amounts[] = { 1 - self.progress, self.progress };
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (int i = 0; i < 2; i++) {
        CGFloat radius = PLReelRadius(amounts[i], HubRadius + 4, FullRadius) * scale;
        CGPoint center = CGPointMake(centers[i].x * scale, centers[i].y * scale);
        self.reels[i].path = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(center.x - radius, center.y - radius, 2 * radius, 2 * radius)].CGPath;
        self.hubs[i].bounds = CGRectMake(0, 0, 2 * HubRadius * scale, 2 * HubRadius * scale);
        self.hubs[i].position = center;
    }
    [CATransaction commit];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat scale = self.bounds.size.width / CassetteWidth;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.pane.frame = CGRectMake(62 * scale, 74 * scale, 176 * scale, 42 * scale);
    self.pane.cornerRadius = 21 * scale;
    [CATransaction commit];
    [self windReels];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat scale = self.bounds.size.width / CassetteWidth;
    CGContextScaleCTM(context, scale, scale);
    NSArray<UIColor *> *colors = PLTapeColors(self.colors);
    void (^fill)(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, UIColor *) = ^(CGFloat x, CGFloat y, CGFloat width, CGFloat height, CGFloat corner, UIColor *color) {
        [color setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x, y, width, height) cornerRadius:corner] fill];
    };
    UIColor *shell = PLHex(0xe9e6df), *shellEdge = PLHex(0xb9b4aa), *paper = PLHex(0xfffdf6), *dark = PLHex(0x6d6880);
    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, 298, 190) cornerRadius:12];
    [shell setFill];
    [body fill];

    // The label, with the title on paper and the stripes below.
    CGContextSaveGState(context);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(16, 14, 268, 130) cornerRadius:7] addClip];
    fill(16, 14, 268, 130, 0, colors[0]);
    fill(16, 14, 268, 40, 0, paper);
    fill(26, 46, 248, 1.5, 0, colors[0]);
    fill(16, 54, 268, 14, 0, colors[1]);
    fill(16, 120, 268, 10, 0, colors[1]);
    fill(16, 130, 268, 7, 0, colors[2]);
    CGContextRestoreGState(context);
    fill(58, 70, 184, 50, 25, colors[2]);

    // The thick part at the bottom, with its holes.
    UIBezierPath *foot = [UIBezierPath bezierPath];
    [foot moveToPoint:CGPointMake(62, 190)];
    [foot addLineToPoint:CGPointMake(72, 155)];
    [foot addLineToPoint:CGPointMake(228, 155)];
    [foot addLineToPoint:CGPointMake(238, 190)];
    [foot closePath];
    foot.lineWidth = 2;
    [PLHex(0xd6d2c8) setFill];
    [foot fill];
    [shellEdge setStroke];
    [foot stroke];
    body.lineWidth = 2;
    [body stroke];
    fill(87, 171, 10, 10, 5, dark);
    fill(203, 171, 10, 10, 5, dark);
    fill(134, 168, 32, 12, 2, dark);
    fill(8, 174, 8, 8, 4, PLHex(0xa8a399));
    fill(284, 174, 8, 8, 4, PLHex(0xa8a399));

    NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
    style.lineBreakMode = NSLineBreakByTruncatingTail;
    NSDictionary *attributes = @{ NSFontAttributeName : PLHandFont(23), NSForegroundColorAttributeName : PLHex(0x2b2540), NSParagraphStyleAttributeName : style };
    CGFloat sideWidth = ceil([self.side sizeWithAttributes:attributes].width);
    [self.title drawInRect:CGRectMake(28, 16, 244 - sideWidth - (sideWidth ? 8 : 0), 30) withAttributes:attributes];
    [self.side drawInRect:CGRectMake(272 - sideWidth, 16, sideWidth + 1, 30) withAttributes:attributes];
}

@end

#pragma mark - Battery

@implementation PLBatteryView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.opaque = NO;
    self.isAccessibilityElement = NO;
    [UIDevice currentDevice].batteryMonitoringEnabled = YES;
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(setNeedsDisplay) name:UIDeviceBatteryLevelDidChangeNotification object:nil];
    [center addObserver:self selector:@selector(setNeedsDisplay) name:UIDeviceBatteryStateDidChangeNotification object:nil];
    return self;
}

- (void)drawRect:(CGRect)rect {
    // -1 if iOS does not say, as in the simulator.
    float level = [UIDevice currentDevice].batteryLevel;
    CGFloat width = self.bounds.size.width - 3, height = self.bounds.size.height;
    [self.tintColor set];
    UIRectFrame(CGRectMake(0, 0, width, height));
    UIRectFill(CGRectMake(width, height / 4, 2, height / 2));
    [PLHex(level >= 0 && level <= 0.2 ? 0xe5484d : 0x4cc25a) setFill];
    UIRectFill(CGRectMake(1.5, 1.5, (width - 3) * (level < 0 ? 1 : level), height - 3));
}

@end

#pragma mark - Lyrics

@interface PLLyricsView () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) PLPalette *palette;
@property (nonatomic) BOOL onPaper;
@property (nonatomic, copy) NSArray<PLLyricLine *> *lines;
@property (nonatomic, copy) NSString *note;
@property (nonatomic) NSUInteger current;
/// The user is reading elsewhere until then.
@property (nonatomic, strong) NSDate *leaveUntil;
@end

/// The distance of the ruled lines on the paper.
static const CGFloat RuledLine = 34;

@implementation PLLyricsView

- (instancetype)initWithPalette:(PLPalette *)palette onPaper:(BOOL)onPaper {
    self = [super initWithFrame:CGRectZero style:UITableViewStylePlain];
    if (!self) return nil;
    _palette = palette;
    _onPaper = onPaper;
    _current = NSNotFound;
    self.dataSource = self;
    self.delegate = self;
    self.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.backgroundColor = palette.paper;
    self.showsVerticalScrollIndicator = NO;
    self.rowHeight = UITableViewAutomaticDimension;
    self.estimatedRowHeight = RuledLine;
    self.contentInset = UIEdgeInsetsMake(onPaper ? RuledLine : 12, 0, 60, 0);
    if (onPaper) {
        UIImage *ruled = Draw(CGSizeMake(8, RuledLine), YES, ^(CGContextRef context) {
            [palette.paper setFill];
            UIRectFill(CGRectMake(0, 0, 8, RuledLine));
            [palette.line setFill];
            UIRectFill(CGRectMake(0, RuledLine - 1, 8, 1));
        });
        self.backgroundView = [[UIView alloc] init];
        self.backgroundView.backgroundColor = [UIColor colorWithPatternImage:ruled];
    }
    return self;
}

- (BOOL)isTimed {
    return self.lines.firstObject.time >= 0 && self.lines.count;
}

- (void)showLines:(NSArray *)lines note:(NSString *)note {
    self.lines = lines;
    self.note = note;
    self.current = NSNotFound;
    self.leaveUntil = nil;
    [self reloadData];
    [self setContentOffset:CGPointMake(0, -self.contentInset.top) animated:NO];
    [self update];
}

- (void)update {
    NSUInteger current = PLLyricLineAt(self.lines, [PLPlayer shared].position + 0.2);
    if (current == self.current) return;
    NSUInteger before = self.current;
    self.current = current;
    for (NSNumber *row in @[ @(before), @(current) ]) {
        if (row.unsignedIntegerValue == NSNotFound) continue;
        NSIndexPath *path = [NSIndexPath indexPathForRow:row.integerValue inSection:0];
        [self styleCell:[self cellForRowAtIndexPath:path] at:row.unsignedIntegerValue];
    }
    BOOL isReading = self.tracking || self.decelerating || (self.leaveUntil && self.leaveUntil.timeIntervalSinceNow > 0);
    if (current == NSNotFound || isReading) return;
    [self scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:(NSInteger)current inSection:0]
                atScrollPosition:UITableViewScrollPositionMiddle
                        animated:self.window != nil];
}

- (void)scrollLines:(NSInteger)lines {
    self.leaveUntil = [NSDate dateWithTimeIntervalSinceNow:4];
    CGFloat lowest = -self.contentInset.top, highest = MAX(lowest, self.contentSize.height + self.contentInset.bottom - self.bounds.size.height);
    CGFloat y = MIN(MAX(self.contentOffset.y + lines * 24, lowest), highest);
    [self setContentOffset:CGPointMake(0, y) animated:NO];
}

- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate {
    self.leaveUntil = [NSDate dateWithTimeIntervalSinceNow:4];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.lines.count ? (NSInteger)self.lines.count : self.note ? 1 : 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"line"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"line"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UILabel *label = PLLabel(nil, nil);
        label.numberOfLines = 0;
        label.tag = 101;
        label.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView addSubview:label];
        CGFloat gap = self.onPaper ? 0 : 5;
        [NSLayoutConstraint activateConstraints:@[
            [label.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:self.onPaper ? 18 : 14],
            [label.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-14],
            [label.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:gap],
            [label.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-gap],
        ]];
    }
    [self styleCell:cell at:(NSUInteger)indexPath.row];
    return cell;
}

- (void)styleCell:(UITableViewCell *)cell at:(NSUInteger)index {
    if (!cell) return;
    UILabel *label = [cell.contentView viewWithTag:101];
    BOOL isCurrent = index == self.current && self.lines.count, isPlain = !self.isTimed;
    NSString *text = self.lines.count ? self.lines[index].text : self.note;
    NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
    CGFloat lineHeight = self.onPaper ? RuledLine : 24;
    style.minimumLineHeight = style.maximumLineHeight = lineHeight;
    // The current line differs in colour only: another size would move everything below it.
    UIFont *font = self.onPaper ? PLHandFont(23) : [self.palette fontOfSize:18 weight:PLWeightSemiBold];
    label.attributedText = [[NSAttributedString alloc] initWithString:text.length ? text : @"\u266a"
                                                           attributes:@{
                                                               NSFontAttributeName : font,
                                                               NSParagraphStyleAttributeName : style,
                                                               NSBaselineOffsetAttributeName : @((lineHeight - font.lineHeight) / 4),
                                                               NSForegroundColorAttributeName : isCurrent && !self.onPaper ? self.palette.accent
                                                                                                : isCurrent || isPlain     ? self.palette.ink
                                                                                                                           : self.palette.dim,
                                                           }];
    cell.backgroundColor = isCurrent && self.onPaper ? self.palette.marker : [UIColor clearColor];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.isTimed) return;
    self.leaveUntil = nil;
    [[PLPlayer shared] seekTo:self.lines[(NSUInteger)indexPath.row].time];
}

@end
