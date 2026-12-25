#import "PLEqualizerView.h"

#import "PLEqualizer.h"
#import "PLPlayer.h"
#import "PLStore.h"

static const CGFloat TrackTop = 26, TextHeight = 18;

@interface PLFader : UIView <UIGestureRecognizerDelegate>
@property (nonatomic) int band;
@property (nonatomic) float gain;
@end

@implementation PLFader {
    UIView *_track, *_middle, *_filled, *_knob;
    UILabel *_value, *_name;
    UIPanGestureRecognizer *_pan;
}

- (instancetype)initWithBand:(int)band {
    self = [super initWithFrame:CGRectZero];
    _band = band;
    NSMutableArray *views = [NSMutableArray array];
    for (int i = 0; i < 4; i++) {
        UIView *view = [[UIView alloc] init];
        view.userInteractionEnabled = NO;
        [self addSubview:view];
        [views addObject:view];
    }
    _track = views[0];
    _middle = views[1];
    _filled = views[2];
    _knob = views[3];
    _track.layer.cornerRadius = 3;
    _knob.layer.cornerRadius = 4;
    _value = [[UILabel alloc] init];
    _name = [[UILabel alloc] init];
    for (UILabel *label in @[ _value, _name ]) {
        label.textAlignment = NSTextAlignmentCenter;
        [self addSubview:label];
    }
    _name.text = PLEqualizerBandName(band);
    _pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(moved:)];
    [self addGestureRecognizer:_pan];
    [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(moved:)]];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = [_name.text stringByAppendingString:@" hertz"];
    self.accessibilityTraits = UIAccessibilityTraitAdjustable;
    return self;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    // A finger on a fader moves the fader, not the list it is in.
    for (UIView *view = self.superview; view; view = view.superview) {
        if ([view isKindOfClass:[UIScrollView class]]) [[(UIScrollView *)view panGestureRecognizer] requireGestureRecognizerToFail:_pan];
    }
}

- (void)showPalette:(PLPalette *)palette {
    _track.backgroundColor = _middle.backgroundColor = palette.line;
    _filled.backgroundColor = palette.accent;
    _knob.backgroundColor = palette.ink;
    _value.font = _name.font = [palette fontOfSize:13 weight:PLWeightSemiBold];
    _value.textColor = palette.ink;
    _name.textColor = palette.dim;
}

- (void)setGain:(float)gain {
    _gain = gain;
    _value.text = gain == 0 ? @"0" : [NSString stringWithFormat:@"%+.0f", gain];
    self.accessibilityValue = [_value.text stringByAppendingString:@" decibels"];
    [self setNeedsLayout];
}

- (CGFloat)trackHeight {
    return self.bounds.size.height - TrackTop - TextHeight - 10;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width, height = [self trackHeight], middle = TrackTop + height / 2;
    CGFloat y = middle - self.gain / PLEqualizerMaxGain * height / 2;
    _value.frame = CGRectMake(0, 2, width, TextHeight);
    _track.frame = CGRectMake(width / 2 - 3, TrackTop, 6, height);
    _middle.frame = CGRectMake(width / 2 - 12, middle - 1, 24, 2);
    _filled.frame = CGRectMake(width / 2 - 3, MIN(y, middle), 6, fabs(y - middle));
    _knob.frame = CGRectMake(width / 2 - 15, y - 7, 30, 14);
    _name.frame = CGRectMake(0, self.bounds.size.height - TextHeight, width, TextHeight);
}

- (void)change:(float)gain {
    gain = roundf(MIN(MAX(gain, -PLEqualizerMaxGain), PLEqualizerMaxGain));
    if (gain == self.gain) return;
    self.gain = gain;
    NSMutableArray *gains = [[PLPlayer shared].equalizer mutableCopy];
    gains[(NSUInteger)self.band] = @(gain);
    [PLPlayer shared].equalizer = gains;
}

- (void)moved:(UIGestureRecognizer *)recognizer {
    CGFloat middle = TrackTop + [self trackHeight] / 2;
    [self change:(float)((middle - [recognizer locationInView:self].y) / ([self trackHeight] / 2) * PLEqualizerMaxGain)];
    // The page says which preset it is now. Not while moving: that would make the row again under the finger.
    if (recognizer.state == UIGestureRecognizerStateEnded) [[PLStore shared] changed];
}

- (void)accessibilityIncrement {
    [self change:self.gain + 2];
}

- (void)accessibilityDecrement {
    [self change:self.gain - 2];
}

@end

@implementation PLEqualizerView {
    NSArray<PLFader *> *_faders;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    NSMutableArray *faders = [NSMutableArray array];
    for (int i = 0; i < PLEqualizerBands; i++) {
        PLFader *fader = [[PLFader alloc] initWithBand:i];
        [self addSubview:fader];
        [faders addObject:fader];
    }
    _faders = faders;
    return self;
}

- (void)showPalette:(PLPalette *)palette {
    for (PLFader *fader in _faders) [fader showPalette:palette];
}

- (void)update {
    NSArray<NSNumber *> *gains = [PLPlayer shared].equalizer;
    for (PLFader *fader in _faders) fader.gain = gains[(NSUInteger)fader.band].floatValue;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width / _faders.count;
    for (PLFader *fader in _faders) fader.frame = CGRectMake(fader.band * width, 0, width, self.bounds.size.height);
}

@end
