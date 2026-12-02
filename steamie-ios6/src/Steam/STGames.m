#import "STControllers.h"
#import "STScreens.h"
#import <QuartzCore/QuartzCore.h>

static NSArray *STTags(void)
{
    return @[
        @[ @19, STText(@"Action", @"Akční") ], @[ @21, STText(@"Adventure", @"Adventury") ],
        @[ @122, @"RPG" ], @[ @492, @"Indie" ], @[ @9, STText(@"Strategy", @"Strategie") ],
        @[ @599, STText(@"Simulation", @"Simulátory") ], @[ @701, STText(@"Sports", @"Sport") ],
        @[ @699, STText(@"Racing", @"Závodní") ], @[ @3859, STText(@"Multiplayer", @"Multiplayer") ],
        @[ @1685, STText(@"Co-op", @"Kooperativní") ]
    ];
}
@interface STFilterController ()
@end
@implementation STFilterController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Store filters", @"Filtry obchodu");
    if (!self.filters)
        self.filters = [NSMutableDictionary dictionary];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Apply", @"Použít")
                                         style:UIBarButtonItemStyleDone
                                        target:self
                                        action:@selector(apply)];
    [[ALTheme shared] applyToTableView:self.tableView];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return 6;
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s
{
    return STText(@"Prices and platform filters apply to loaded results. Load more games to extend the "
                  @"selection. Prices use the selected store country.",
                  @"Cena a platforma filtrují načtené výsledky. Načti další hry pro širší výběr. Ceny "
                  @"odpovídají vybrané zemi obchodu.");
}
- (UIView *)tableView:(UITableView *)t viewForFooterInSection:(NSInteger)s
{
    return STFeatureFooter(t, [self tableView:t titleForFooterInSection:s]);
}
- (CGFloat)tableView:(UITableView *)t heightForFooterInSection:(NSInteger)s
{
    return STFeatureFooterHeight(t, [self tableView:t titleForFooterInSection:s]);
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    NSArray *titles = @[
        STText(@"Minimum price", @"Minimální cena"), STText(@"Maximum price", @"Maximální cena"),
        STText(@"Platform", @"Platforma"), STText(@"Genre / tag", @"Žánr / tag"),
        STText(@"Free games only", @"Pouze hry zdarma"), STText(@"Reset filters", @"Vymazat filtry")
    ];
    NSString *value = @"";
    if (ip.row < 2)
        value = [self.filters[ip.row == 0 ? @"min" : @"max"] description] ?: STText(@"Any", @"Libovolná");
    if (ip.row == 2)
        value = STNStr(self.filters[@"platform"]) ?: STText(@"Any", @"Libovolná");
    if (ip.row == 3)
    {
        value = STText(@"Any", @"Libovolný");
        for (NSArray *tag in STTags())
            if ([tag[0] isEqual:self.filters[@"tag"]])
                value = tag[1];
    }
    UITableViewCell *c = STRow(t, titles[(NSUInteger)ip.row], value, YES);
    if (ip.row == 4)
    {
        UISwitch *s = [UISwitch new];
        s.on = [self.filters[@"free"] boolValue];
        [s addTarget:self action:@selector(free:) forControlEvents:UIControlEventValueChanged];
        c.accessoryView = s;
    }
    return c;
}
- (void)free:(UISwitch *)s
{
    self.filters[@"free"] = @(s.on);
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    __weak STFilterController *weak = self;
    if (ip.row < 2)
    {
        NSString *key = ip.row == 0 ? @"min" : @"max";
        STPrompt(self,
                 ip.row == 0
                     ? STText(@"Minimum price", @"Minimální cena")
                     : STText(@"Maximum price (blank = no limit)", @"Maximální cena (prázdné = bez limitu)"),
                 [self.filters[key] description], NO, ^(NSString *s) {
                     s = [s stringByReplacingOccurrencesOfString:@"," withString:@"."];
                     if (s.length)
                     {
                         NSScanner *scanner = [NSScanner scannerWithString:s];
                         double n = 0;
                         if (![scanner scanDouble:&n] || !scanner.isAtEnd || n < 0)
                         {
                             STInfo(STText(@"Enter a non-negative price.", @"Zadej nezápornou cenu."));
                             return;
                         }
                         weak.filters[key] = @(n);
                     }
                     else
                         [weak.filters removeObjectForKey:key];
                     [weak.tableView reloadData];
                 });
    }
    if (ip.row == 2)
        STChoose(self, STText(@"Platform", @"Platforma"),
                 @[ STText(@"Any", @"Libovolná"), @"Windows", @"macOS", @"Linux" ], ^(NSInteger i) {
                     if (i == 0)
                         [weak.filters removeObjectForKey:@"platform"];
                     else
                         weak.filters[@"platform"] = @[ @"", @"windows", @"mac", @"linux" ][(NSUInteger)i];
                     [weak.tableView reloadData];
                 });
    if (ip.row == 3)
    {
        NSMutableArray *names = [NSMutableArray arrayWithObject:STText(@"Any", @"Libovolný")];
        for (NSArray *tag in STTags())
            [names addObject:tag[1]];
        STChoose(self, STText(@"Genre", @"Žánr"), names, ^(NSInteger i) {
            if (i == 0)
                [weak.filters removeObjectForKey:@"tag"];
            else
                weak.filters[@"tag"] = STNArr(STTags()[(NSUInteger)i - 1])[0];
            [weak.tableView reloadData];
        });
    }
    if (ip.row == 5)
    {
        [self.filters removeAllObjects];
        [t reloadData];
    }
}
- (void)apply
{
    if (self.filters[@"min"] && self.filters[@"max"] &&
        [self.filters[@"min"] doubleValue] > [self.filters[@"max"] doubleValue])
    {
        STInfo(STText(@"Minimum price cannot exceed maximum price.",
                      @"Minimální cena nemůže být vyšší než maximální."));
        return;
    }
    if (self.changed)
        self.changed([self.filters copy]);
    [self.navigationController popViewControllerAnimated:YES];
}
@end

@interface STGameListController () <UISearchBarDelegate>
@property(nonatomic, strong) NSArray *filtered;
@property(nonatomic, strong) UISearchBar *search;
@property(nonatomic, strong) UISegmentedControl *segments;
@property(nonatomic, strong) NSDictionary *filters;
@property(nonatomic, strong) STNHTTPTask *task;
@property(nonatomic, strong) UILabel *summaryLabel;
@property(nonatomic, copy) NSString *message;
@property(nonatomic) BOOL loading;
@property(nonatomic) BOOL more;
@property(nonatomic) BOOL grid;
@property(nonatomic) NSInteger sectionChoice;
@property(nonatomic) NSUInteger page;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) NSInteger sortMode;
@property(nonatomic) CGFloat lastWidth;
@property(nonatomic, copy) NSString *loadedAccount;
@end
@implementation STGameListController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.grid = [[STData value:@"gridMode"
                      fallback:@(UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad)] boolValue];
    self.filters = [self.mode isEqualToString:@"tag"] ? STNDict([self.games firstObject])
                                                      : STNDict([STData value:@"storeFilters" fallback:@{}]);
    self.search = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    self.search.delegate = self;
    self.search.placeholder = [self.mode isEqualToString:@"store"]
                                  ? STText(@"Search Steam games", @"Hledat hry na Steamu")
                                  : STText(@"Filter games", @"Filtrovat hry");
    BOOL tabs = [self.mode isEqualToString:@"store"] || [self.mode isEqualToString:@"library"];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, tabs ? 148 : 78)];
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.summaryLabel = [[UILabel alloc] initWithFrame:CGRectMake(14, 8, 292, tabs ? 40 : 24)];
    self.summaryLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.summaryLabel.font = [UIFont boldSystemFontOfSize:16];
    self.summaryLabel.backgroundColor = [UIColor clearColor];
    self.summaryLabel.numberOfLines = 2;
    [header addSubview:self.summaryLabel];
    if (tabs)
    {
        NSArray *names=[self.mode isEqualToString:@"store"] ? @[STText(@"Deals",@"Slevy"),STText(@"New",@"Nové"),STText(@"Popular",@"Populární"),STText(@"Soon",@"Brzy")] : @[STText(@"All",@"Vše"),STText(@"Pinned",@"Připnuté"),STText(@"Recent",@"Nedávné"),STText(@"Collections",@"Kolekce")];
        self.segments = [[UISegmentedControl alloc] initWithItems:names];
        self.segments.frame = CGRectMake(12, 54, 296, 32);
        self.segments.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.segments.segmentedControlStyle = UISegmentedControlStyleBar;
        self.segments.selectedSegmentIndex = 0;
        [self.segments addTarget:self action:@selector(section:) forControlEvents:UIControlEventValueChanged];
        [header addSubview:self.segments];
    }
    self.search.frame = CGRectMake(0, tabs ? 104 : 34, 320, 44);
    self.search.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [header addSubview:self.search];
    self.tableView.tableHeaderView = header;
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Options", @"Možnosti")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(menu)];
    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Community", @"Komunita")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(moreScreen)];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(dataChanged:)
                                                 name:@"SteamDataChanged"
                                               object:nil];
    if (self.games.count && [self.mode isEqualToString:@"collection"])
        [self filter];
    else
        [self reload:NO];
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    [[ALTheme shared] applyToTableView:self.tableView];
    [[ALTheme shared] applyToSearchBar:self.search];
    self.summaryLabel.textColor = [[ALTheme shared] primaryTextColor];
    if (self.loadedAccount && ![self.loadedAccount isEqualToString:STSID()])
    {
        self.games = @[];
        self.filtered = @[];
        [self reload:NO];
    }
    else
        [self filter];
}
- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGFloat width = self.tableView.bounds.size.width;
    if (fabs(width - self.lastWidth) > .5)
    {
        self.lastWidth = width;
        [self.tableView reloadData];
    }
}
- (void)dealloc
{
    [self.task cancel];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)dataChanged:(NSNotification *)n
{
    if ([n.object isEqual:@"favorites"])
        [self filter];
}
- (void)moreScreen
{
    [self.navigationController
        pushViewController:[[STMoreController alloc] initWithStyle:UITableViewStyleGrouped]
                  animated:YES];
}
- (void)section:(UISegmentedControl *)s
{
    self.sectionChoice = s.selectedSegmentIndex;
    if ([self.mode isEqualToString:@"store"])
        [self reload:NO];
    else if (self.sectionChoice == 3)
    {
        STCollectionsController *c = [[STCollectionsController alloc] initWithStyle:UITableViewStyleGrouped];
        c.games = self.games;
        [self.navigationController pushViewController:c animated:YES];
        self.segments.selectedSegmentIndex = 0;
        self.sectionChoice = 0;
    }
    else
        [self filter];
}
- (NSInteger)columns
{
    if (!self.grid)
        return 1;
    CGFloat width = self.tableView.bounds.size.width;
    return MAX(2, MIN(4, (NSInteger)floor(width / 240.)));
}
- (void)menu
{
    __weak STGameListController *weak = self;
    NSMutableArray *names = [NSMutableArray arrayWithArray:@[
        STText(@"Refresh", @"Obnovit"),
        self.grid ? STText(@"List view", @"Zobrazení seznamu") : STText(@"Cover grid", @"Mřížka obalů"),
        STText(@"Sort A–Z", @"Řadit A–Z"), STText(@"Most played", @"Nejvíce hrané"),
        STText(@"Recently played", @"Nedávno hrané"), STText(@"Wishlist", @"Seznam přání"),
        STText(@"Cart", @"Košík")
    ]];
    if ([self.mode isEqualToString:@"store"])
        [names addObject:STText(@"Store filters", @"Filtry obchodu")];
    STChoose(self, self.title, names, ^(NSInteger i) {
        if (i == 0)
            [weak reload:NO];
        if (i == 1)
        {
            weak.grid = !weak.grid;
            [STData setValue:@(weak.grid) key:@"gridMode"];
            [weak.tableView reloadData];
        }
        if (i >= 2 && i <= 4)
        {
            weak.sortMode = i - 2;
            [weak filter];
        }
        if (i == 5)
        {
            STGameListController *c = [[STGameListController alloc] initWithStyle:UITableViewStylePlain];
            c.mode = @"wishlist";
            c.title = STText(@"Steam wishlist", @"Steam wishlist");
            [weak.navigationController pushViewController:c animated:YES];
        }
        if (i == 6)
            [weak.navigationController
                pushViewController:[[STCartController alloc] initWithStyle:UITableViewStyleGrouped]
                          animated:YES];
        if (i == 7)
        {
            STFilterController *c = [[STFilterController alloc] initWithStyle:UITableViewStyleGrouped];
            c.filters = [weak.filters mutableCopy];
            c.changed = ^(NSDictionary *f) {
                weak.filters = f;
                [STData setValue:f key:@"storeFilters"];
                [weak reload:NO];
            };
            [weak.navigationController pushViewController:c animated:YES];
        }
    });
}
- (void)reload:(BOOL)append
{
    if (self.loading)
    {
        [self.task cancel];
        self.loading = NO;
    }
    self.loading = YES;
    self.generation++;
    NSUInteger gen = self.generation;
    [self.task cancel];
    self.loadedAccount = STSID();
    if (!append)
    {
        self.page = 0;
        if (![self.mode isEqualToString:@"collection"])
            self.games = @[];
    }
    NSString *mode = self.mode ?: @"library";
    self.message = STText(@"Loading games…", @"Načítání her…");
    __weak STGameListController *weak = self;
    STResult finish = ^(id raw, NSError *e) {
        STGameListController *self = weak;
        if (!self || gen != self.generation)
            return;
        self.loading = NO;
        NSArray *items = STNArr(raw);
        NSDictionary *r = STNDict(raw);
        if (r)
        {
            items = STNArr(r[@"items"]);
            self.more = [r[@"more"] boolValue];
        }
        else
            self.more = NO;
        if (items)
        {
            if (append)
                self.games = [self.games ?: @[] arrayByAddingObjectsFromArray:items];
            else
                self.games = items;
        }
        self.message =
            e ? [NSString stringWithFormat:STText(@"Offline / unavailable: %@", @"Offline / nedostupné: %@"),
                                           e.localizedDescription]
              : STText(@"No games match this selection.", @"Výběru neodpovídají žádné hry.");
        [self filter];
    };
    if ([mode isEqualToString:@"store"])
    {
        NSArray *keys = @[ @"specials", @"new_releases", @"top_sellers", @"coming_soon" ];
        self.task = [STServices store:keys[(NSUInteger)self.sectionChoice]
                                query:self.search.text
                              filters:self.filters
                                 page:self.page
                           completion:finish];
    }
    else if ([mode isEqualToString:@"tag"])
    {
        NSDictionary *tag = self.filters;
        self.task = [STServices store:@""
                                query:[tag[@"tag"] integerValue] > 0 ? @"" : tag[@"query"]
                              filters:@{@"tag" : tag[@"tag"] ?: @0}
                                 page:self.page
                           completion:finish];
    }
    else if ([mode isEqualToString:@"wishlist"])
        self.task = [STServices wishlist:self.steamid completion:finish];
    else if ([mode isEqualToString:@"collection"])
    {
        finish(self.games, nil);
    }
    else
        self.task = [STServices library:self.steamid completion:finish];
    [self.tableView reloadData];
}
- (void)filter
{
    NSMutableArray *a = [NSMutableArray array];
    NSString *term = self.search.text ?: @"";
    BOOL store = [self.mode isEqualToString:@"store"];
    for (NSDictionary *g in self.games)
    {
        NSString *name = STNStr(g[@"name"]) ?: STID(g);
        if (!store && term.length &&
            [name rangeOfString:term options:NSCaseInsensitiveSearch].location == NSNotFound)
            continue;
        if ([self.mode isEqualToString:@"library"] && self.sectionChoice == 1 &&
            ![[STData favorites] containsObject:STID(g)])
            continue;
        if ([self.mode isEqualToString:@"library"] && self.sectionChoice == 2 &&
            [g[@"rtime_last_played"] doubleValue] <= 0)
            continue;
        if (store)
        {
            NSString *platform = STNStr(self.filters[@"platform"]);
            NSDictionary *p = STNDict(g[@"platforms"]);
            if (platform.length && ![p[platform] boolValue] &&
                ![g[[platform stringByAppendingString:@"_available"]] boolValue])
                continue;
            NSDictionary *price = STNDict(g[@"price_overview"]) ?: STNDict(g[@"price"]);
            id amount = price[@"final"] ?: g[@"final_price"];
            if (amount)
            {
                double n = [amount doubleValue] / 100.;
                if (self.filters[@"min"] && n < [self.filters[@"min"] doubleValue])
                    continue;
                if (self.filters[@"max"] && n > [self.filters[@"max"] doubleValue])
                    continue;
            }
            else if (self.filters[@"min"] || self.filters[@"max"])
                continue;
            if ([self.filters[@"free"] boolValue] && ![g[@"is_free"] boolValue] &&
                !(amount && [amount doubleValue] == 0))
                continue;
        }
        [a addObject:g];
    }
    NSInteger sort = self.sortMode;
    if ([self.mode isEqualToString:@"library"] && self.sectionChoice == 2)
        sort = 2;
    self.filtered = [a sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        BOOL af = [[STData favorites] containsObject:STID(a)],
             bf = [[STData favorites] containsObject:STID(b)];
        if (!store && af != bf)
            return af ? NSOrderedAscending : NSOrderedDescending;
        if (sort == 1)
            return [b[@"playtime_forever"] compare:a[@"playtime_forever"]];
        if (sort == 2)
            return [b[@"rtime_last_played"] compare:a[@"rtime_last_played"]];
        return [STNStr(a[@"name"]) ?: STID(a) localizedCaseInsensitiveCompare:STNStr(b[@"name"]) ?: STID(b)];
    }];
    self.summaryLabel.text =
        [NSString stringWithFormat:@"%@ · %lu %@", self.title ?: @"Steamie",
                                   (unsigned long)self.filtered.count, STText(@"games", @"her")];
    [self.tableView reloadData];
}
- (void)searchBar:(UISearchBar *)s textDidChange:(NSString *)q
{
    if (![self.mode isEqualToString:@"store"])
        [self filter];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)s
{
    [s resignFirstResponder];
    if ([self.mode isEqualToString:@"store"])
        [self reload:NO];
    else
        [self filter];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    NSUInteger n = (self.filtered.count + (NSUInteger)[self columns] - 1) / (NSUInteger)[self columns];
    return MAX((NSUInteger)1, n) + (self.more ? 1 : 0);
}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip
{
    NSUInteger rows = (self.filtered.count + (NSUInteger)[self columns] - 1) / (NSUInteger)[self columns];
    if (!self.filtered.count || (NSUInteger)ip.row >= rows)
        return 76;
    if (!self.grid)
        return 82;
    CGFloat width = (t.bounds.size.width - 12 * ([self columns] + 1)) / [self columns];
    return width * .467 + 76;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    NSInteger cols = [self columns];
    NSUInteger offset = (NSUInteger)ip.row * (NSUInteger)cols;
    if (!self.filtered.count)
        return STRow(t, self.message,
                     STText(@"Tap to refresh or sign in", @"Klepni pro obnovení nebo přihlášení"), YES);
    if (offset >= self.filtered.count)
        return STRow(t, STText(@"Load more", @"Načíst další"), @"", YES);
    if (!self.grid)
    {
        NSDictionary *g = self.filtered[offset];
        UITableViewCell *c =
            STRow(t, g[@"name"] ?: STID(g),
                  [self.mode isEqualToString:@"library"]
                      ? [NSString stringWithFormat:@"%.1f h", [g[@"playtime_forever"] doubleValue] / 60.]
                      : STMoney(g),
                  YES);
        STImageView *im = [[STImageView alloc] initWithFrame:CGRectMake(0, 0, 112, 55)];
        im.contentMode = UIViewContentModeScaleAspectFit;
        [im loadURL:[self image:g]];
        c.accessoryView = im;
        return c;
    }
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"tiles"];
    if (!c)
        c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"tiles"];
    for (UIView *v in [c.contentView.subviews copy])
        [v removeFromSuperview];
    c.backgroundColor = [[ALTheme shared] backgroundColor];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    CGFloat width = (t.bounds.size.width - 12 * (cols + 1)) / cols;
    for (NSInteger i = 0; i < cols && offset + (NSUInteger)i < self.filtered.count; i++)
    {
        NSUInteger index = offset + (NSUInteger)i;
        NSDictionary *g = self.filtered[index];
        UIButton *tile = [UIButton buttonWithType:UIButtonTypeCustom];
        tile.tag = (NSInteger)index;
        tile.frame = CGRectMake(12 + i * (width + 12), 6, width, width * .467 + 64);
        [tile setBackgroundImage:[[ALTheme shared] cardBackgroundImage] forState:UIControlStateNormal];
        [tile setBackgroundImage:[[ALTheme shared] cardBackgroundImageHighlighted]
                        forState:UIControlStateHighlighted];
        [tile addTarget:self action:@selector(tile:) forControlEvents:UIControlEventTouchUpInside];
        STImageView *image =
            [[STImageView alloc] initWithFrame:CGRectMake(5, 5, width - 10, (width - 10) * .467)];
        image.contentMode = UIViewContentModeScaleAspectFill;
        image.clipsToBounds = YES;
        image.layer.cornerRadius = 4;
        [image loadURL:[self image:g]];
        [tile addSubview:image];
        UILabel *title =
            [[UILabel alloc] initWithFrame:CGRectMake(8, CGRectGetMaxY(image.frame) + 3, width - 16, 32)];
        title.numberOfLines = 2;
        title.font = [UIFont boldSystemFontOfSize:13];
        title.backgroundColor = [UIColor clearColor];
        title.textColor = [[ALTheme shared] primaryTextColor];
        title.text = g[@"name"] ?: STID(g);
        [tile addSubview:title];
        UILabel *price =
            [[UILabel alloc] initWithFrame:CGRectMake(8, CGRectGetMaxY(title.frame), width - 16, 20)];
        price.backgroundColor = [UIColor clearColor];
        price.font = [UIFont systemFontOfSize:12];
        price.textColor = [[ALTheme shared] accentColor];
        price.text =
            [self.mode isEqualToString:@"library"] || [self.mode isEqualToString:@"collection"]
                ? [NSString stringWithFormat:@"%@%.1f h",
                                             [[STData favorites] containsObject:STID(g)] ? @"★ " : @"",
                                             [g[@"playtime_forever"] doubleValue] / 60.]
                : STMoney(g);
        [tile addSubview:price];
        [c.contentView addSubview:tile];
    }
    return c;
}
- (NSString *)image:(NSDictionary *)g
{
    NSString *url = [STData lowData] ? STNStr(g[@"tiny_image"]) ?: STNStr(g[@"small_capsule_image"])
                                     : STNStr(g[@"header_image"]);
    if (!url.length)
        url = STNStr(g[@"header_image"]);
    return url
               ?: [NSString stringWithFormat:@"https://cdn.akamai.steamstatic.com/steam/apps/%@/header.jpg",
                                             STID(g)];
}
- (void)tile:(UIButton *)b
{
    if (b.tag >= 0 && (NSUInteger)b.tag < self.filtered.count)
        [self open:self.filtered[(NSUInteger)b.tag]];
}
- (void)open:(NSDictionary *)g
{
    if ([self.mode isEqualToString:@"newsHub"] || [self.mode isEqualToString:@"achievementsHub"])
    {
        STListController *c = [[STListController alloc] initWithStyle:UITableViewStyleGrouped];
        c.mode = [self.mode isEqualToString:@"newsHub"] ? @"news" : @"achievements";
        c.game = g;
        [self.navigationController pushViewController:c animated:YES];
    }
    else
        STOpenGame(self, g);
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    NSUInteger index = (NSUInteger)ip.row * (NSUInteger)[self columns];
    if (index < self.filtered.count)
        [self open:self.filtered[index]];
    else if (self.more)
    {
        self.page++;
        [self reload:YES];
    }
    else if (![STAccounts active])
    {
        [self.navigationController
            pushViewController:[[STAccountsController alloc] initWithStyle:UITableViewStyleGrouped]
                      animated:YES];
    }
    else
        [self reload:NO];
}
@end

@implementation STStoreController
- (void)viewDidLoad
{
    self.mode = @"store";
    self.title = STText(@"Store", @"Obchod");
    [super viewDidLoad];
}
@end
@implementation STLibraryController
- (void)viewDidLoad
{
    self.mode = @"library";
    self.title = STText(@"Library", @"Knihovna");
    [super viewDidLoad];
}
@end

@implementation STCollectionsController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Collections", @"Kolekce");
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                      target:self
                                                      action:@selector(add)];
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    [[ALTheme shared] applyToTableView:self.tableView];
    [self.tableView reloadData];
}
- (NSArray *)names
{
    return
        [[[STData collections] allKeys] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}
- (void)add
{
    __weak STCollectionsController *weak = self;
    STPrompt(self, STText(@"New collection", @"Nová kolekce"), @"", NO, ^(NSString *name) {
        name = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (!name.length || name.length > 60)
            return;
        if ([STData collections][name])
        {
            STInfo(STText(@"That collection already exists.", @"Kolekce už existuje."));
            return;
        }
        [STData setCollection:name appids:weak.assignAppID ? @[ weak.assignAppID ] : @[]];
        [weak.tableView reloadData];
    });
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return MAX((NSUInteger)1, [self names].count);
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    NSArray *names = [self names];
    if (!names.count)
        return STRow(t, STText(@"Create your first collection with +", @"Vytvoř první kolekci tlačítkem +"),
                     @"", NO);
    NSString *name = names[(NSUInteger)ip.row];
    NSArray *ids = STNArr([STData collections][name]);
    UITableViewCell *c = STRow(
        t, name, [NSString stringWithFormat:STText(@"%lu games", @"%lu her"), (unsigned long)ids.count], YES);
    if (self.assignAppID && [ids containsObject:self.assignAppID])
        c.accessoryType = UITableViewCellAccessoryCheckmark;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    NSArray *names = [self names];
    if (!names.count)
    {
        [self add];
        return;
    }
    NSString *name = names[(NSUInteger)ip.row];
    NSMutableArray *ids = [STNArr([STData collections][name]) mutableCopy] ?: [NSMutableArray array];
    if (self.assignAppID)
    {
        if ([ids containsObject:self.assignAppID])
            [ids removeObject:self.assignAppID];
        else
            [ids addObject:self.assignAppID];
        [STData setCollection:name appids:ids];
        [t reloadData];
        return;
    }
    NSArray *games = self.games ?: STNArr([STData cached:[@"library-" stringByAppendingString:STSID()]]);
    NSMutableDictionary *metadata = [NSMutableDictionary dictionary];
    for (NSDictionary *game in games)
        metadata[STID(game)] = game;
    NSMutableArray *a = [NSMutableArray array];
    for (NSString *appid in ids)
    {
        NSDictionary *g =
            metadata[appid] ?: STNDict([STData cached:[@"detail-" stringByAppendingString:appid]]);
        if (!g)
            g = @{@"id" : appid, @"name" : [@"Steam #" stringByAppendingString:appid]};
        [a addObject:g];
    }
    STGameListController *c = [[STGameListController alloc] initWithStyle:UITableViewStylePlain];
    c.mode = @"collection";
    c.title = name;
    c.games = a;
    [self.navigationController pushViewController:c animated:YES];
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip
{
    return [self names].count > 0;
}
- (void)tableView:(UITableView *)t
    commitEditingStyle:(UITableViewCellEditingStyle)s
     forRowAtIndexPath:(NSIndexPath *)ip
{
    if (s == UITableViewCellEditingStyleDelete)
    {
        [STData deleteCollection:[self names][(NSUInteger)ip.row]];
        [t reloadData];
    }
}
@end

@implementation STMoreController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Steam community", @"Komunita Steam");
    self.tableView.rowHeight = 60;
    [[ALTheme shared] applyToTableView:self.tableView];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return 10;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    NSArray *names = @[
        STText(@"Friends and player search", @"Přátelé a vyhledávání hráčů"), STText(@"Messages", @"Zprávy"),
        STText(@"Group chats", @"Skupinové chaty"), STText(@"Friends activity", @"Aktivita přátel"),
        STText(@"Wishlist", @"Seznam přání"), STText(@"Cart", @"Košík"),
        STText(@"Game news", @"Herní novinky"), STText(@"Achievements", @"Achievementy"),
        STText(@"Playtime statistics", @"Statistiky hraní"), STText(@"Collections", @"Kolekce")
    ];
    return STRow(t, names[(NSUInteger)ip.row], @"", YES);
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    UIViewController *c = nil;
    if (ip.row == 0)
        c = [[STFriendsController alloc] initWithStyle:UITableViewStylePlain];
    if (ip.row == 1 || ip.row == 2 || ip.row == 3 || ip.row == 8)
    {
        STListController *list = [[STListController alloc] initWithStyle:UITableViewStyleGrouped];
        list.mode = ip.row == 1   ? @"sessions"
                    : ip.row == 2 ? @"groups"
                    : ip.row == 3 ? @"activity"
                                  : @"stats";
        c = list;
    }
    if (ip.row == 4 || ip.row == 6 || ip.row == 7)
    {
        STGameListController *list = [[STGameListController alloc] initWithStyle:UITableViewStylePlain];
        list.mode = ip.row == 4 ? @"wishlist" : ip.row == 6 ? @"newsHub" : @"achievementsHub";
        list.title = ip.row == 4   ? STText(@"Wishlist", @"Seznam přání")
                     : ip.row == 6 ? STText(@"Choose a game", @"Vyber hru")
                                   : STText(@"Choose achievements", @"Vyber achievementy");
        c = list;
    }
    if (ip.row == 5)
        c = [[STCartController alloc] initWithStyle:UITableViewStyleGrouped];
    if (ip.row == 9)
        c = [[STCollectionsController alloc] initWithStyle:UITableViewStyleGrouped];
    if (c)
        [self.navigationController pushViewController:c animated:YES];
}
@end
