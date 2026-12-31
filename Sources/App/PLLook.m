#import "PLLook.h"

#import "PLCoverFlow.h"
#import "PLEqualizerView.h"
#import "PLPlayer.h"
#import "PLSong.h"

NSString *const PLTabNames[4] = { @"Songs", @"Playlists", @"Search", @"Settings" };
NSString *const PLTabIcons[4] = { @"songs", @"lists", @"search", @"gear" };

@interface PLLook ()
@property (nonatomic, strong) PLCoverFlow *coverFlow;
@property (nonatomic, weak) id<PLHost> host;
@property (nonatomic, strong) PLPalette *palette;
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, weak) PLPage *shownPage;
@end

#if PL_DEMO
UIEdgeInsets PLDemoInsets = { 20, 0, 0, 0 };
#endif

@implementation PLLook

- (UIEdgeInsets)insets {
#if PL_DEMO
    return PLDemoInsets;
#endif
    return self.view.safeAreaInsets;
}

- (CGFloat)topInset {
    return MAX(20, self.insets.top);
}

- (CGFloat)bottomInset {
    return self.insets.bottom;
}

- (void)viewSafeAreaInsetsDidChange {
    [super viewSafeAreaInsetsDidChange];
    [self.view setNeedsLayout];
}

- (instancetype)initWithHost:(id<PLHost>)host palette:(PLPalette *)palette {
    self = [super initWithNibName:nil bundle:nil];
    if (!self) return nil;
    _host = host;
    _palette = palette;
    return self;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return self.palette.isLight ? UIStatusBarStyleDefault : UIStatusBarStyleLightContent;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = self.palette.background;
    UITableView *table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    table.dataSource = self;
    table.delegate = self;
    table.backgroundColor = [UIColor clearColor];
    table.separatorStyle = UITableViewCellSeparatorStyleNone;
    table.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    table.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    table.indicatorStyle = self.palette.isLight ? UIScrollViewIndicatorStyleBlack : UIScrollViewIndicatorStyleWhite;
    table.sectionIndexColor = self.palette.dim;
    table.sectionIndexBackgroundColor = [UIColor clearColor];
    table.sectionIndexTrackingBackgroundColor = [UIColor clearColor];
    table.estimatedRowHeight = table.estimatedSectionHeaderHeight = table.estimatedSectionFooterHeight = 0;
    [table addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(tableWasHeld:)]];
    self.table = table;

    UITextField *field = [[UITextField alloc] init];
    field.delegate = self;
    field.returnKeyType = UIReturnKeySearch;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.clearButtonMode = UITextFieldViewModeWhileEditing;
    field.enablesReturnKeyAutomatically = YES;
    field.accessibilityLabel = @"Search";
    [field addTarget:self action:@selector(searchDidChange) forControlEvents:UIControlEventEditingChanged];
    self.searchField = field;
}

- (void)showPageFrom:(NSInteger)direction {
    [self keepPlace];
    [self.view endEditing:YES];
    self.shownPage = self.host.page;
    self.searchField.text = self.host.page.query;
    [self.table reloadData];
    [self.table layoutIfNeeded];
    CGFloat y = self.host.page.scrollFraction * self.table.contentSize.height;
    CGFloat highest = MAX(0, self.table.contentSize.height - self.table.bounds.size.height);
    [self.table setContentOffset:CGPointMake(0, MIN(y, highest)) animated:NO];
    [self fillCovers];
}

- (void)pageDidChange {
    if (!self.searchField.isFirstResponder) self.searchField.text = self.host.page.query;
    [self.table reloadData];
    [self fillCovers];
}

- (BOOL)showsCovers {
    return self.host.page.kind == PLPageCovers;
}

- (UIColor *)pageColor {
    return self.palette.background;
}

- (void)placeCovers {
    BOOL isShown = self.showsCovers;
    self.table.hidden = isShown;
    if (isShown && !self.coverFlow) {
        self.coverFlow = [[PLCoverFlow alloc] initWithPalette:self.palette color:self.pageColor];
        __weak typeof(self) weakSelf = self;
        self.coverFlow.onSelect = ^(NSInteger index) { weakSelf.host.page.selectedRow = index; };
        self.coverFlow.onPick = ^(NSInteger index) { [weakSelf pickRowAt:index]; };
        [self.table.superview insertSubview:self.coverFlow aboveSubview:self.table];
    }
    self.coverFlow.hidden = !isShown;
    if (isShown) self.coverFlow.frame = self.table.frame;
}

- (void)fillCovers {
    if (self.showsCovers) [self.coverFlow showRows:self.host.page.rows selected:self.host.page.selectedRow];
}

- (void)moveCoversTo:(NSInteger)index {
    [self.coverFlow moveTo:index];
}

- (void)keepPlace {
    if (!self.shownPage || self.table.contentSize.height <= 0) return;
    self.shownPage.scrollFraction = MAX(0, self.table.contentOffset.y) / self.table.contentSize.height;
}

- (void)showScreenAnimated:(BOOL)animated {
    [self.view endEditing:YES];
}

- (void)playerDidChange {
    for (UITableViewCell *cell in self.table.visibleCells) [cell setNeedsLayout];
}

- (void)playerDidMove {
}

- (void)lyricsDidChange {
}

- (void)didPickSong {
}

- (BOOL)showsSheets {
    return NO;
}

- (void)showSheet:(PLPage *)page {
}

- (UITableViewCell *)cellForRow:(PLRow *)row at:(NSInteger)index {
    return [[UITableViewCell alloc] init];
}

- (CGFloat)heightOfRow:(PLRow *)row {
    return 50;
}

- (BOOL)isCurrent:(PLRow *)row {
    return row.kind == PLRowSong && [row.song isEqual:[PLPlayer shared].song];
}

#pragma mark - Search

- (void)searchDidChange {
    if (self.host.page.changeQuery) self.host.page.changeQuery(self.searchField.text, NO);
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    if (self.host.page.changeQuery) self.host.page.changeQuery(textField.text, YES);
    return NO;
}

#pragma mark - Rows

// A page with letters has a section for each, so that iOS shows the letters at the side.

- (NSInteger)indexOfPath:(NSIndexPath *)path {
    PLPage *page = self.host.page;
    return path.row + (page.letters ? page.letterRows[(NSUInteger)path.section].integerValue : 0);
}

- (NSIndexPath *)pathOfIndex:(NSInteger)index {
    PLPage *page = self.host.page;
    NSInteger section = 0, first = 0;
    for (NSUInteger i = 0; page.letters && i < page.letterRows.count; i++) {
        if (page.letterRows[i].integerValue > index) break;
        section = (NSInteger)i;
        first = page.letterRows[i].integerValue;
    }
    return [NSIndexPath indexPathForRow:index - first inSection:section];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.host.page.letters ? (NSInteger)self.host.page.letters.count : 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    PLPage *page = self.host.page;
    if (!page.letters) return (NSInteger)page.rows.count;
    NSUInteger next = (NSUInteger)section + 1;
    NSInteger end = next < page.letterRows.count ? page.letterRows[next].integerValue : (NSInteger)page.rows.count;
    return end - page.letterRows[(NSUInteger)section].integerValue;
}

- (NSArray<NSString *> *)sectionIndexTitlesForTableView:(UITableView *)tableView {
    return self.host.page.letters;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    PLPage *page = self.host.page;
    NSInteger index = [self indexOfPath:indexPath];
    if (page.loadMore && index + 5 >= (NSInteger)page.rows.count) {
        // Not while the table is being filled.
        dispatch_async(dispatch_get_main_queue(), ^{
            // Held here, because it takes itself out of the page.
            void (^loadMore)(PLPage *) = page.loadMore;
            if (loadMore) loadMore(page);
        });
    }
    PLRow *row = page.rows[(NSUInteger)index];
    return row.kind == PLRowEqualizer ? [self equalizerCell] : [self cellForRow:row at:index];
}

/// The same in all looks but for its colours.
- (UITableViewCell *)equalizerCell {
    UITableViewCell *cell = [self.table dequeueReusableCellWithIdentifier:@"equalizer"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"equalizer"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [UIColor clearColor];
        PLEqualizerView *view = [[PLEqualizerView alloc] initWithFrame:CGRectInset(cell.contentView.bounds, 8, 4)];
        view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        view.tag = 101;
        [view showPalette:self.palette];
        [cell.contentView addSubview:view];
    }
    [(PLEqualizerView *)[cell.contentView viewWithTag:101] update];
    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    PLRow *row = self.host.page.rows[(NSUInteger)[self indexOfPath:indexPath]];
    // Leaves room for the first presets.
    return row.kind == PLRowEqualizer ? MIN(200, tableView.bounds.size.height - 60) : [self heightOfRow:row];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    [self pickRowAt:[self indexOfPath:indexPath]];
}

- (void)pickRowAt:(NSInteger)index {
    PLPage *page = self.host.page;
    if (index < 0 || index >= (NSInteger)page.rows.count) return;
    PLRow *row = page.rows[(NSUInteger)index];
    page.selectedRow = index;
    if (!row.action) return;
    [self.view endEditing:YES];
    row.action();
    if (row.kind == PLRowSong) [self didPickSong];
}

- (void)holdRowAt:(NSInteger)index {
    PLPage *page = self.host.page;
    if (index < 0 || index >= (NSInteger)page.rows.count) return;
    page.selectedRow = index;
    if (page.rows[(NSUInteger)index].holdAction) page.rows[(NSUInteger)index].holdAction();
}

- (void)tableWasHeld:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateBegan) return;
    NSIndexPath *path = [self.table indexPathForRowAtPoint:[recognizer locationInView:self.table]];
    if (path) [self holdRowAt:[self indexOfPath:path]];
}

@end

@interface PLFilterBar ()
@property (nonatomic, weak) PLPage *page;
@end

@implementation PLFilterBar

- (void)showPage:(PLPage *)page palette:(PLPalette *)palette font:(UIFont *)font height:(CGFloat)height corner:(CGFloat)corner {
    if (!self.page) self.contentOffset = CGPointMake(-self.contentInset.left, 0);
    self.page = page;
    self.showsHorizontalScrollIndicator = NO;
    for (UIView *view in self.subviews) [view removeFromSuperview];
    CGFloat x = 0;
    CGRect chosen = CGRectZero;
    for (NSUInteger i = 0; i < page.filters.count; i++) {
        BOOL isOn = (NSInteger)i == page.filter;
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = (NSInteger)i;
        button.titleLabel.font = font;
        button.backgroundColor = isOn ? palette.accent : palette.chip;
        button.layer.cornerRadius = corner;
        [button setTitle:page.filters[i] forState:UIControlStateNormal];
        [button setTitleColor:isOn ? palette.accentInk : palette.ink forState:UIControlStateNormal];
        if (isOn) button.accessibilityTraits |= UIAccessibilityTraitSelected;
        [button addTarget:self action:@selector(filterWasPicked:) forControlEvents:UIControlEventTouchUpInside];
        CGFloat width = ceil([button sizeThatFits:CGSizeZero].width) + 22;
        button.frame = CGRectMake(x, 0, width, height);
        if (isOn) chosen = button.frame;
        x += width + 6;
        [self addSubview:button];
    }
    // No height: a bar that is a little lower than its keys could otherwise be dragged up and down.
    self.contentSize = CGSizeMake(MAX(0, x - 6), 0);
    self.alwaysBounceVertical = NO;
    // Bars get their size later than their keys.
    CGFloat left = CGRectGetMinX(chosen), right = CGRectGetMaxX(chosen);
    dispatch_async(dispatch_get_main_queue(), ^{
        CGFloat width = self.bounds.size.width, at = self.contentOffset.x;
        if (width <= 0) return;
        if (right + self.contentInset.right > at + width) at = right + self.contentInset.right - width;
        if (left - self.contentInset.left < at) at = left - self.contentInset.left;
        self.contentOffset = CGPointMake(at, 0);
    });
}

- (void)filterWasPicked:(UIButton *)button {
    if (self.page.changeFilter) self.page.changeFilter(button.tag);
}

@end
