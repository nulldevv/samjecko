#import "OGGridViewController.h"
#import "OGFiltersViewController.h"
#import "OGLocationViewController.h"
#import "OGProfileViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGClient.h"
#import "OGAuth.h"
#import "OGMediaCache.h"
#import "OGModels.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

@protocol OGGridRowCellDelegate <NSObject>
- (void)gridRowSelectedProfile:(OGProfile *)profile;
@end

@interface OGGridTileView : UIControl
@property (nonatomic, strong) UIImageView *photoView;
@property (nonatomic, strong) UIView *scrimView;
@property (nonatomic, strong) UIView *onlineDot;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *metaLabel;
@property (nonatomic, strong) UILabel *badgeLabel;
@property (nonatomic, strong) OGProfile *profile;
@end

@implementation OGGridTileView

- (instancetype)initWithFrame:(CGRect)frame
{
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [OGTheme cardBg];
        self.layer.borderColor = [OGTheme hairline].CGColor;
        self.layer.borderWidth = 1.0f;
        self.clipsToBounds = YES;

        _photoView = [[UIImageView alloc] initWithFrame:self.bounds];
        _photoView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _photoView.contentMode = UIViewContentModeScaleAspectFill;
        _photoView.clipsToBounds = YES;
        [self addSubview:_photoView];

        _scrimView = [[UIView alloc] initWithFrame:CGRectMake(0, frame.size.height - 34, frame.size.width, 34)];
        _scrimView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
        _scrimView.backgroundColor = [UIColor colorWithWhite:0.04f alpha:0.74f];
        _scrimView.userInteractionEnabled = NO;
        [self addSubview:_scrimView];

        _onlineDot = [[UIView alloc] initWithFrame:CGRectMake(5, 8, 8, 8)];
        _onlineDot.layer.cornerRadius = 4.0f;
        _onlineDot.backgroundColor = [OGTheme onlineGreen];
        [_scrimView addSubview:_onlineDot];

        _nameLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 2, frame.size.width - 20, 16)];
        _nameLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        _nameLabel.backgroundColor = [UIColor clearColor];
        _nameLabel.font = [UIFont boldSystemFontOfSize:12.0f];
        _nameLabel.textColor = [OGTheme textPrimary];
        [_scrimView addSubview:_nameLabel];

        _metaLabel = [[UILabel alloc] initWithFrame:CGRectMake(5, 18, frame.size.width - 10, 13)];
        _metaLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        _metaLabel.backgroundColor = [UIColor clearColor];
        _metaLabel.font = [UIFont systemFontOfSize:10.0f];
        _metaLabel.textColor = [OGTheme goldLight];
        [_scrimView addSubview:_metaLabel];

        _badgeLabel = [[UILabel alloc] initWithFrame:CGRectMake(4, 4, 34, 15)];
        _badgeLabel.backgroundColor = [OGTheme gold];
        _badgeLabel.textColor = [UIColor blackColor];
        _badgeLabel.font = [UIFont boldSystemFontOfSize:9.0f];
        [OGTheme setAlignment:UITextAlignmentCenter onLabel:_badgeLabel];
        _badgeLabel.layer.cornerRadius = 3.0f;
        _badgeLabel.clipsToBounds = YES;
        [self addSubview:_badgeLabel];
    }
    return self;
}

- (void)configureWithProfile:(OGProfile *)p
{
    self.profile = p;
    [[OGMediaCache shared] setImageForImageView:self.photoView url:[p bestThumbURL] placeholder:[OGTheme tilePlaceholderImage]];

    self.onlineDot.hidden = !p.isOnline;
    CGRect nf = self.nameLabel.frame;
    nf.origin.x = p.isOnline ? 16.0f : 5.0f;
    nf.size.width = self.scrimView.bounds.size.width - nf.origin.x - 4.0f;
    self.nameLabel.frame = nf;

    self.nameLabel.text = p.displayName.length ? p.displayName : [NSString stringWithFormat:@"%lld", p.profileId];
    NSMutableArray *meta = [NSMutableArray array];
    if (p.age > 0 && p.showAge) [meta addObject:[NSString stringWithFormat:@"%ld", (long)p.age]];
    if (p.hasDistance) [meta addObject:[OGTheme formatDistance:p.distanceMeters]];
    self.metaLabel.text = [meta componentsJoinedByString:@" • "];

    if (p.isFavorite) {
        self.badgeLabel.hidden = NO;
        self.badgeLabel.text = @"★ FAV";
    } else if (p.isNew) {
        self.badgeLabel.hidden = NO;
        self.badgeLabel.text = @"NEW";
    } else {
        self.badgeLabel.hidden = YES;
    }
}

@end

@interface OGGridRowCell : UITableViewCell
@property (nonatomic, weak) id<OGGridRowCellDelegate> delegate;
@property (nonatomic, strong) NSMutableArray *tiles;
- (void)configureWithProfiles:(NSArray *)rowProfiles columns:(NSInteger)cols;
@end

@implementation OGGridRowCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = [OGTheme obsidianBg];
        self.contentView.backgroundColor = [OGTheme obsidianBg];
        _tiles = [NSMutableArray array];
    }
    return self;
}

- (void)configureWithProfiles:(NSArray *)rowProfiles columns:(NSInteger)cols
{
    while ((NSInteger)self.tiles.count < cols) {
        OGGridTileView *tv = [[OGGridTileView alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
        [tv addTarget:self action:@selector(onTileTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.contentView addSubview:tv];
        [self.tiles addObject:tv];
    }
    CGFloat w = self.contentView.bounds.size.width;
    CGFloat gap = 3.0f;
    CGFloat tileSize = floorf((w - gap * (cols + 1)) / (float)cols);
    CGFloat h = self.contentView.bounds.size.height - gap;
    if (h < 40) h = tileSize;

    for (NSInteger i = 0; i < (NSInteger)self.tiles.count; i++) {
        OGGridTileView *tv = [self.tiles objectAtIndex:i];
        if (i < (NSInteger)rowProfiles.count && i < cols) {
            tv.hidden = NO;
            tv.frame = CGRectMake(gap + i * (tileSize + gap), gap * 0.5f, tileSize, h);
            [tv configureWithProfile:[rowProfiles objectAtIndex:i]];
        } else {
            tv.hidden = YES;
            tv.profile = nil;
        }
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    NSInteger visibleCols = 0;
    for (OGGridTileView *tv in self.tiles) {
        if (!tv.hidden) visibleCols++;
    }
    if (visibleCols == 0) return;
    NSInteger cols = 0;
    // Maintain constant column geometry matching table columns
    for (OGGridTileView *tv in self.tiles) {
        if (tv.profile) cols++;
    }
    cols = MAX(cols, visibleCols);
    CGFloat w = self.contentView.bounds.size.width;
    // Use stored number of columns implied by width on iPhone/iPad
    NSInteger targetCols = OGIsPad() ? (w > 820 ? 5 : 4) : (w > 460 ? 4 : 3);
    CGFloat gap = 3.0f;
    CGFloat tileSize = floorf((w - gap * (targetCols + 1)) / (float)targetCols);
    CGFloat h = MAX(40.0f, self.contentView.bounds.size.height - gap);
    for (NSInteger i = 0; i < (NSInteger)self.tiles.count; i++) {
        OGGridTileView *tv = [self.tiles objectAtIndex:i];
        if (!tv.hidden) {
            tv.frame = CGRectMake(gap + i * (tileSize + gap), gap * 0.5f, tileSize, h);
        }
    }
}

- (void)onTileTapped:(OGGridTileView *)sender
{
    if (sender.profile) {
        [self.delegate gridRowSelectedProfile:sender.profile];
    }
}

@end

@interface OGGridViewController () <UITableViewDataSource, UITableViewDelegate, OGGridRowCellDelegate, UIAlertViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *filterStrip;
@property (nonatomic, strong) UIButton *locBtn;
@property (nonatomic, strong) UIButton *allBtn;
@property (nonatomic, strong) UIButton *onlineBtn;
@property (nonatomic, strong) UIButton *freshBtn;
@property (nonatomic, strong) UIButton *favBtn;
@property (nonatomic, strong) UIButton *moreFilterBtn;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) id refreshControl;

@property (nonatomic, strong) NSMutableArray *profiles;
@property (nonatomic, strong) OGGridFilters *filters;
@property (nonatomic, strong) NSNumber *nextPage;
@property (nonatomic) BOOL loading;
@end

@implementation OGGridViewController

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.profiles = [NSMutableArray array];
    self.filters = [[OGGridFilters alloc] init];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Locate")
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(onOpenLocation)];

    UIBarButtonItem *idBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"ID")
                                                              style:UIBarButtonItemStylePlain
                                                             target:self
                                                             action:@selector(onOpenById)];
    UIBarButtonItem *refBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                            target:self
                                                                            action:@selector(onReload)];
    self.navigationItem.rightBarButtonItems = @[refBtn, idBtn];

    [self buildFilterStrip];
    [self buildTable];
    [self updateTitleAndChips];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onLocationChanged) name:OGLocationDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitleAndChips) name:OGWebSocketStateNotification object:nil];

    [self loadPage:0 reset:YES];
}

- (NSInteger)columnCount
{
    CGFloat w = self.view.bounds.size.width;
    if (OGIsPad()) return (w > 820.0f) ? 5 : 4;
    return (w > 460.0f) ? 4 : 3;
}

- (UIButton *)makeChipWithTitle:(NSString *)t target:(SEL)sel x:(CGFloat)x width:(CGFloat)w
{
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(x, 6, w, 28);
    [b setTitle:t forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:11.0f];
    b.layer.cornerRadius = 14.0f;
    b.layer.borderWidth = 1.0f;
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)buildFilterStrip
{
    CGFloat w = self.view.bounds.size.width;
    self.filterStrip = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 40)];
    self.filterStrip.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.filterStrip.backgroundColor = [OGTheme elevatedBg];
    [self.view addSubview:self.filterStrip];

    UIScrollView *chipsScroll = [[UIScrollView alloc] initWithFrame:self.filterStrip.bounds];
    chipsScroll.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    chipsScroll.showsHorizontalScrollIndicator = NO;
    [self.filterStrip addSubview:chipsScroll];

    CGFloat x = 8.0f;
    self.locBtn = [self makeChipWithTitle:@"⌖ Prague" target:@selector(onOpenLocation) x:x width:92]; x += 98;
    self.allBtn = [self makeChipWithTitle:L(@"All") target:@selector(onChipAll) x:x width:48]; x += 54;
    self.onlineBtn = [self makeChipWithTitle:L(@"Online") target:@selector(onChipOnline) x:x width:62]; x += 68;
    self.freshBtn = [self makeChipWithTitle:L(@"Fresh") target:@selector(onChipFresh) x:x width:58]; x += 64;
    self.favBtn = [self makeChipWithTitle:@"★ Favs" target:@selector(onChipFav) x:x width:64]; x += 70;
    self.moreFilterBtn = [self makeChipWithTitle:L(@"Filters...") target:@selector(onOpenFilters) x:x width:72]; x += 80;

    [chipsScroll addSubview:self.locBtn];
    [chipsScroll addSubview:self.allBtn];
    [chipsScroll addSubview:self.onlineBtn];
    [chipsScroll addSubview:self.freshBtn];
    [chipsScroll addSubview:self.favBtn];
    [chipsScroll addSubview:self.moreFilterBtn];
    chipsScroll.contentSize = CGSizeMake(x, 40);

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 39, w, 1)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = [OGTheme hairline];
    [self.filterStrip addSubview:line];
}

- (void)buildTable
{
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 40, w, h - 40) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    [OGTheme styleTableView:self.tableView];
    [self.view addSubview:self.tableView];

    Class rcCls = NSClassFromString(@"UIRefreshControl");
    if (rcCls) {
        id rc = [[rcCls alloc] init];
        [rc addTarget:self action:@selector(onReload) forControlEvents:UIControlEventValueChanged];
        [rc setValue:[OGTheme gold] forKey:@"tintColor"];
        [self.tableView addSubview:(UIView *)rc];
        self.refreshControl = rc;
    }

    self.emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, 120, w - 48, 60)];
    self.emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.emptyLabel.backgroundColor = [UIColor clearColor];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.emptyLabel];
    self.emptyLabel.font = [UIFont systemFontOfSize:14.0f];
    self.emptyLabel.textColor = [OGTheme textSecondary];
    self.emptyLabel.numberOfLines = 0;
    self.emptyLabel.hidden = YES;
    [self.tableView addSubview:self.emptyLabel];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    self.spinner.center = CGPointMake(w * 0.5f, h * 0.45f);
    self.spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];
}

- (void)styleChip:(UIButton *)btn active:(BOOL)active
{
    btn.backgroundColor = active ? [OGTheme gold] : [OGTheme cardBg];
    [btn setTitleColor:(active ? [UIColor blackColor] : [OGTheme textPrimary]) forState:UIControlStateNormal];
    btn.layer.borderColor = active ? [OGTheme goldLight].CGColor : [OGTheme hairline].CGColor;
}

- (void)updateTitleAndChips
{
    NSString *wsTag = [OGClient shared].webSocketConnected ? @" ●" : @"";
    NSString *demoTag = [TNSettings demoMode] ? @" (Demo)" : @"";
    self.title = [NSString stringWithFormat:@"OGrind%@%@", demoTag, wsTag];

    NSString *loc = [TNSettings lastLocationName] ?: L(@"Location");
    [self.locBtn setTitle:[NSString stringWithFormat:@"⌖ %@", [TNUtils truncate:loc to:11]] forState:UIControlStateNormal];
    [self styleChip:self.locBtn active:NO];

    BOOL anyQuick = self.filters.onlineOnly || self.filters.freshOnly || self.filters.favoritesOnly;
    [self styleChip:self.allBtn active:!anyQuick && !self.filters.hasActiveFilters];
    [self styleChip:self.onlineBtn active:self.filters.onlineOnly];
    [self styleChip:self.freshBtn active:self.filters.freshOnly];
    [self styleChip:self.favBtn active:self.filters.favoritesOnly];
    [self styleChip:self.moreFilterBtn active:self.filters.hasActiveFilters];
}

- (void)onLocationChanged
{
    [self updateTitleAndChips];
    [self loadPage:0 reset:YES];
}

- (void)onReload
{
    [self loadPage:0 reset:YES];
}

- (void)loadPage:(NSInteger)page reset:(BOOL)reset
{
    if (self.loading) return;
    self.loading = YES;
    if (reset && !self.profiles.count) [self.spinner startAnimating];
    self.emptyLabel.hidden = YES;

    [[OGClient shared] fetchCascadeWithFilters:self.filters page:page completion:^(NSArray *items, NSNumber *nextPage, NSError *error) {
        self.loading = NO;
        [self.spinner stopAnimating];
        if (self.refreshControl && [self.refreshControl respondsToSelector:@selector(endRefreshing)]) {
            [self.refreshControl performSelector:@selector(endRefreshing)];
        }
        if (error) {
            if (!self.profiles.count) {
                self.emptyLabel.text = error.localizedDescription;
                self.emptyLabel.hidden = NO;
            }
            return;
        }
        if (reset) [self.profiles removeAllObjects];
        if (items.count) [self.profiles addObjectsFromArray:items];
        self.nextPage = nextPage;
        self.emptyLabel.hidden = (self.profiles.count > 0);
        if (!self.profiles.count) self.emptyLabel.text = L(@"No nearby profiles match your current filters.");
        [self.tableView reloadData];
    }];
}

#pragma mark - Chips & Modals

- (void)onChipAll
{
    [self.filters reset];
    [self updateTitleAndChips];
    [self loadPage:0 reset:YES];
}

- (void)onChipOnline
{
    self.filters.onlineOnly = !self.filters.onlineOnly;
    [self updateTitleAndChips];
    [self loadPage:0 reset:YES];
}

- (void)onChipFresh
{
    self.filters.freshOnly = !self.filters.freshOnly;
    [self updateTitleAndChips];
    [self loadPage:0 reset:YES];
}

- (void)onChipFav
{
    self.filters.favoritesOnly = !self.filters.favoritesOnly;
    [self updateTitleAndChips];
    [self loadPage:0 reset:YES];
}

- (void)onOpenFilters
{
    OGFiltersViewController *vc = [[OGFiltersViewController alloc] initWithStyle:UITableViewStyleGrouped];
    vc.filters = self.filters;
    vc.onApply = ^(OGGridFilters *updated) {
        self.filters = updated;
        [self updateTitleAndChips];
        [self loadPage:0 reset:YES];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [OGTheme styleNavigationController:nav];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)onOpenLocation
{
    OGLocationViewController *vc = [[OGLocationViewController alloc] init];
    vc.onLocationSelected = ^(double lat, double lon, NSString *name) {
        [self updateTitleAndChips];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [OGTheme styleNavigationController:nav];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)onOpenById
{
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Open Profile by ID")
                                                 message:L(@"Enter a numeric Profile ID:")
                                                delegate:self
                                       cancelButtonTitle:L(@"Cancel")
                                       otherButtonTitles:L(@"Open"), nil];
    av.alertViewStyle = UIAlertViewStylePlainTextInput;
    [av textFieldAtIndex:0].keyboardType = UIKeyboardTypeNumberPad;
    [av show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == 1) {
        long long pid = [[alertView textFieldAtIndex:0].text longLongValue];
        if (pid > 0) {
            OGProfileViewController *vc = [[OGProfileViewController alloc] init];
            vc.profileId = pid;
            [self.navigationController pushViewController:vc animated:YES];
        }
    }
}

#pragma mark - Table DataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    NSInteger cols = [self columnCount];
    return (NSInteger)((self.profiles.count + cols - 1) / cols);
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    NSInteger cols = [self columnCount];
    CGFloat w = tableView.bounds.size.width;
    CGFloat gap = 3.0f;
    CGFloat tileSize = floorf((w - gap * (cols + 1)) / (float)cols);
    return tileSize + gap;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"GridRow";
    OGGridRowCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[OGGridRowCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.delegate = self;
    }

    NSInteger cols = [self columnCount];
    NSInteger start = indexPath.row * cols;
    NSInteger len = MIN(cols, (NSInteger)self.profiles.count - start);
    NSArray *slice = (len > 0) ? [self.profiles subarrayWithRange:NSMakeRange((NSUInteger)start, (NSUInteger)len)] : @[];
    [cell configureWithProfiles:slice columns:cols];

    if (self.nextPage && start + len >= (NSInteger)self.profiles.count - cols && !self.loading) {
        [self loadPage:[self.nextPage integerValue] reset:NO];
    }
    return cell;
}

- (void)gridRowSelectedProfile:(OGProfile *)profile
{
    OGProfileViewController *vc = [[OGProfileViewController alloc] init];
    vc.profile = profile;
    vc.profileId = profile.profileId;
    vc.profileList = [self.profiles copy];
    NSUInteger idx = [self.profiles indexOfObject:profile];
    vc.currentIndex = (idx == NSNotFound) ? 0 : (NSInteger)idx;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)didRotateFromInterfaceOrientation:(UIInterfaceOrientation)fromInterfaceOrientation
{
    [super didRotateFromInterfaceOrientation:fromInterfaceOrientation];
    [self.tableView reloadData];
}

@end
