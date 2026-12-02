#import "STControllers.h"
#import "STScreens.h"

@interface STGameController ()
@property(nonatomic, strong) NSDictionary *details;
@property(nonatomic, strong) NSDictionary *browse;
@property(nonatomic, strong) NSDictionary *reviewSummary;
@property(nonatomic, strong) NSMutableArray *tasks;
@property(nonatomic, copy) NSString *message;
@property(nonatomic, copy) NSString *account;
@property(nonatomic) BOOL wished;
@property(nonatomic) BOOL busy;
@property(nonatomic, strong) STImageView *hero;
@end
@implementation STGameController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = self.game[@"name"] ?: @"Steam";
    self.account = STSID();
    self.tasks = [NSMutableArray array];
    self.details = STNDict([STData cached:[@"detail-" stringByAppendingString:STID(self.game)]]);
    self.tableView.rowHeight = 64;
    self.hero = [[STImageView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width,
                                                              MIN(280, self.view.bounds.size.width * 0.46))];
    self.hero.contentMode = UIViewContentModeScaleAspectFill;
    self.hero.clipsToBounds = YES;
    self.hero.userInteractionEnabled = YES;
    [self.hero addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self
                                                                            action:@selector(gallery)]];
    self.tableView.tableHeaderView = self.hero;
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                      target:self
                                                      action:@selector(reload)];
    [self reload];
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    [[ALTheme shared] applyToTableView:self.tableView];
    [self.tableView reloadData];
}
- (void)dealloc
{
    for (STNHTTPTask *t in self.tasks)
        [t cancel];
}
- (void)reload
{
    for (STNHTTPTask *t in self.tasks)
        [t cancel];
    [self.tasks removeAllObjects];
    NSString *gid = STID(self.game);
    __weak STGameController *weak = self;
    [self.tasks
        addObject:
            [STServices
                   details:gid
                completion:^(id d, NSError *e) {
                    if (![weak.account isEqualToString:STSID()])
                        return;
                    weak.details = STNDict(d);
                    weak.message =
                        e ? STText(@"Offline or unavailable — showing saved details where possible.",
                                   @"Offline nebo nedostupné — zobrazuji uložené údaje, pokud jsou dostupné.")
                          : nil;
                    [weak.hero
                        loadURL:STNStr(weak.details[@"header_image"]) ?: STNStr(weak.game[@"header_image"])];
                    [weak.tableView reloadData];
                }]];
    [self.tasks addObject:[STServices catalog:@[ @{@"appid" : @([gid integerValue])} ]
                                   completion:^(id raw, NSError *e) {
                                       NSArray *a = STNArr(raw);
                                       if (a.count)
                                           weak.browse = a[0];
                                       [weak.tableView reloadData];
                                   }]];
    [self.tasks addObject:[STServices reviews:gid
                                      filters:@{}
                                       cursor:nil
                                   completion:^(id raw, NSError *e) {
                                       NSDictionary *d = STNDict(raw);
                                       weak.reviewSummary = STNDict(d[@"query_summary"]);
                                       [weak.tableView reloadData];
                                   }]];
    if (![STData cached:@"tagNames"])
        [self.tasks addObject:[STServices call:@"Store"
                                        method:@"GetTagList"
                                        fields:@{@"language" : STLanguage()}
                                          auth:NO
                                         write:NO
                                    completion:^(id raw, NSError *e) {
                                        NSDictionary *r = STNDict(raw);
                                        NSMutableDictionary *tags = [NSMutableDictionary dictionary];
                                        for (NSDictionary *tag in STNArr(r[@"tags"]))
                                            if (tag[@"tagid"] && tag[@"name"])
                                                tags[STNStr(tag[@"tagid"])] = tag[@"name"];
                                        if (tags.count)
                                            [STData cache:tags key:@"tagNames"];
                                    }]];
    if ([STAccounts active])
        [self.tasks addObject:[STServices wishlist:nil
                                        completion:^(id raw, NSError *e) {
                                            if (e)
                                                return;
                                            weak.wished = NO;
                                            for (NSDictionary *g in STNArr(raw))
                                                if ([STID(g) isEqualToString:gid])
                                                    weak.wished = YES;
                                            [weak.tableView reloadData];
                                        }]];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t
{
    return 5;
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    NSInteger counts[] = {5, 7, 2, 4, 4};
    return counts[s];
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s
{
    return @[
        STText(@"Steam store", @"Obchod Steam"), STText(@"Game information", @"Informace o hře"),
        STText(@"Media", @"Média"), STText(@"Community", @"Komunita"), STText(@"My library", @"Moje knihovna")
    ][(NSUInteger)s];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s
{
    return s == 0 ? self.message : nil;
}
- (UIView *)tableView:(UITableView *)t viewForFooterInSection:(NSInteger)s
{
    return STFeatureFooter(t, [self tableView:t titleForFooterInSection:s]);
}
- (CGFloat)tableView:(UITableView *)t heightForFooterInSection:(NSInteger)s
{
    return STFeatureFooterHeight(t, [self tableView:t titleForFooterInSection:s]);
}
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s
{
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(18, 0, t.bounds.size.width - 36, 34)];
    l.text = [@"   " stringByAppendingString:[self tableView:t titleForHeaderInSection:s]];
    l.font = [UIFont boldSystemFontOfSize:16];
    l.textColor = [[ALTheme shared] secondaryTextColor];
    l.backgroundColor = [UIColor clearColor];
    return l;
}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s
{
    return 36;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    NSString *title = @"", *detail = @"";
    NSString *gid = STID(self.game);
    NSDictionary *d = self.details ?: self.game;
    if (ip.section == 0)
    {
        NSArray *titles = @[
            STMoney(d),
            self.wished ? STText(@"Remove from Steam wishlist", @"Odebrat ze Steam wishlistu")
                        : STText(@"Add to Steam wishlist", @"Přidat do Steam wishlistu"),
            STText(@"Add to account cart", @"Přidat do košíku účtu"),
            STText(@"Open official Steam / checkout", @"Oficiální Steam / dokončení nákupu"),
            STText(@"Share game", @"Sdílet hru")
        ];
        title = titles[(NSUInteger)ip.row];
        detail = ip.row == 0   ? STText(@"Current regional price", @"Aktuální cena pro vybranou zemi")
                 : ip.row == 1 ? STText(@"Synchronizes with your real Steam account",
                                        @"Synchronizace se skutečným účtem Steam")
                               : @"";
    }
    if (ip.section == 1)
    {
        NSArray *titles = @[
            STText(@"Full description", @"Celý popis"),
            STText(@"System requirements", @"Systémové požadavky"),
            STText(@"Genres and tags", @"Žánry a tagy"), STText(@"Platforms", @"Platformy"),
            STText(@"Controllers and Steam Deck", @"Ovladače a Steam Deck"),
            STText(@"Release and developer", @"Vydání a vývojář"), STText(@"Similar games", @"Podobné hry")
        ];
        title = titles[(NSUInteger)ip.row];
        if (ip.row == 0)
            detail = STPlain(d[@"short_description"]);
        if (ip.row == 2)
        {
            NSMutableArray *names = [NSMutableArray array];
            for (NSDictionary *g in STNArr(d[@"genres"]))
                if (g[@"description"])
                    [names addObject:g[@"description"]];
            detail = [names componentsJoinedByString:@", "];
        }
        if (ip.row == 3)
        {
            NSDictionary *p = STNDict(d[@"platforms"]);
            NSMutableArray *names = [NSMutableArray array];
            for (NSString *key in @[ @"windows", @"mac", @"linux" ])
                if ([p[key] boolValue])
                    [names addObject:key];
            detail = [names componentsJoinedByString:@" · "];
        }
        if (ip.row == 5)
            detail =
                [NSString stringWithFormat:@"%@ · %@", STNStr(STNDict(d[@"release_date"])[@"date"]) ?: @"",
                                           [STNArr(d[@"developers"]) componentsJoinedByString:@", "] ?: @""];
    }
    if (ip.section == 2)
    {
        title = ip.row == 0 ? STText(@"Screenshot gallery", @"Galerie screenshotů")
                            : STText(@"Trailers", @"Trailery");
        detail = [NSString stringWithFormat:@"%lu", (unsigned long)(ip.row == 0 ? [self screenshots].count
                                                                                : [self trailers].count)];
    }
    if (ip.section == 3)
    {
        NSArray *titles = @[
            STText(@"Player ratings", @"Hodnocení hráčů"),
            STText(@"Read and filter reviews", @"Číst a filtrovat recenze"),
            STText(@"News and patch notes", @"Novinky a patch notes"),
            STText(@"Achievements", @"Achievementy")
        ];
        title = titles[(NSUInteger)ip.row];
        if (ip.row == 0)
        {
            NSDictionary *q = self.reviewSummary;
            detail = [NSString
                stringWithFormat:@"%@ · %@ / %@",
                                 STNStr(q[@"review_score_desc"]) ?: STText(@"Loading…", @"Načítání…"),
                                 STNStr(q[@"total_positive"]) ?: @"—", STNStr(q[@"total_reviews"]) ?: @"—"];
        }
    }
    if (ip.section == 4)
    {
        NSArray *titles = @[
            [[STData favorites] containsObject:gid] ? STText(@"Unpin favorite", @"Odepnout oblíbenou hru")
                                                    : STText(@"Pin as favorite", @"Připnout oblíbenou hru"),
            STText(@"Add to a collection", @"Přidat do kolekce"),
            STText(@"My private note", @"Moje soukromá poznámka"),
            STText(@"Save details for offline use", @"Uložit detail pro offline použití")
        ];
        title = titles[(NSUInteger)ip.row];
        if (ip.row == 2)
            detail = [STData value:[@"note-" stringByAppendingString:gid] fallback:@""];
    }
    return STRow(t, title, detail, YES);
}
- (NSArray *)screenshots
{
    NSArray *legacy = STNArr(self.details[@"screenshots"]);
    if (legacy.count)
        return legacy;
    NSMutableArray *images = [NSMutableArray array];
    NSString *format = STNStr(STNDict(self.browse[@"assets"])[@"asset_url_format"]);
    for (NSDictionary *row in STNArr(STNDict(self.browse[@"screenshots"])[@"all_ages_screenshots"]))
    {
        NSString *url = STNStr(row[@"filename"]);
        if (url.length && ![url hasPrefix:@"http"] && format.length)
        {
            url = [format stringByReplacingOccurrencesOfString:@"${FILENAME}" withString:url];
            if (![url hasPrefix:@"http"])
                url =
                    [@"https://shared.akamai.steamstatic.com/store_item_assets/" stringByAppendingString:url];
        }
        if (STSafeURL(url))
            [images addObject:@{@"path_full" : STSafeURL(url)}];
    }
    return images;
}
- (NSArray *)trailers
{
    NSMutableArray *a = [NSMutableArray array];
    for (NSDictionary *m in STNArr(self.details[@"movies"]))
    {
        NSDictionary *p = STNDict(m[@"mp4"]);
        NSString *url = STNStr(p[@"480"]) ?: STNStr(p[@"max"]);
        // Current appdetails omits the legacy MP4 field but keeps its movie ID.
        // Steam still serves these full H.264/AAC files in store_trailers.
        if (!url.length && [m[@"id"] longLongValue] > 0)
            url = [NSString
                stringWithFormat:
                    @"https://video.akamai.steamstatic.com/store_trailers/steam/apps/%@/movie480.mp4",
                    m[@"id"]];
        if (STSafeURL(url))
            [a addObject:@{@"name" : m[@"name"] ?: @"Trailer", @"url" : STSafeURL(url)}];
    }
    if (a.count)
        return a;
    NSDictionary *all = STNDict(self.browse[@"trailers"]);
    NSArray *trailers = [(STNArr(all[@"highlights"])
                              ?: @[]) arrayByAddingObjectsFromArray:STNArr(all[@"other_trailers"]) ?: @[]];
    for (NSDictionary *m in trailers)
    {
        NSString *format = STNStr(m[@"trailer_url_format"]);
        for (NSDictionary *source in STNArr(m[@"trailer_480p"]))
        {
            NSString *type = [STNStr(source[@"type"]) lowercaseString], *name = STNStr(source[@"filename"]);
            if ([type rangeOfString:@"mp4"].location == NSNotFound || !name.length)
                continue;
            NSString *url = [name hasPrefix:@"http"]
                                ? name
                                : [format stringByReplacingOccurrencesOfString:@"${FILENAME}"
                                                                    withString:name];
            if (url.length && ![url hasPrefix:@"http"])
                url = [@"https://video.akamai.steamstatic.com/store_trailers/" stringByAppendingString:url];
            if (STSafeURL(url))
            {
                [a addObject:@{@"name" : m[@"trailer_name"] ?: @"Trailer", @"url" : STSafeURL(url)}];
                break;
            }
        }
    }
    return a;
}
- (void)gallery
{
    NSArray *a = [self screenshots];
    if (!a.count)
    {
        STInfo(STText(@"No screenshots are available.", @"Screenshoty nejsou dostupné."));
        return;
    }
    STGalleryController *c = [STGalleryController new];
    c.images = a;
    [self.navigationController pushViewController:c animated:YES];
}
- (void)needAccount
{
    STAccountsController *c = [[STAccountsController alloc] initWithStyle:UITableViewStyleGrouped];
    [self.navigationController pushViewController:c animated:YES];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    if (self.busy)
        return;
    NSString *gid = STID(self.game);
    NSDictionary *d = self.details ?: self.game;
    __weak STGameController *weak = self;
    if (ip.section == 0)
    {
        if (ip.row == 0 || ip.row == 3)
        {
            STLinkController *c = [STLinkController new];
            c.url = ip.row == 3 ? @"https://store.steampowered.com/cart/"
                                : [NSString stringWithFormat:@"https://store.steampowered.com/app/%@/", gid];
            [self.navigationController pushViewController:c animated:YES];
        }
        if (ip.row == 4)
        {
            [UIPasteboard generalPasteboard].string =
                [NSString stringWithFormat:@"https://store.steampowered.com/app/%@/", gid];
            STInfo(STText(@"Store link copied.", @"Odkaz zkopírován."));
        }
        if (ip.row == 1)
        {
            if (![STAccounts active])
            {
                [self needAccount];
                return;
            }
            self.busy = YES;
            BOOL next = !self.wished;
            [self.tasks addObject:[STServices setWishlist:gid
                                                  present:next
                                               completion:^(id r, NSError *e) {
                                                   weak.busy = NO;
                                                   if (e)
                                                       STInfo(e.localizedDescription);
                                                   else
                                                   {
                                                       weak.wished = next;
                                                       [weak.tableView reloadData];
                                                   }
                                               }]];
        }
        if (ip.row == 2)
        {
            if (![STAccounts active])
            {
                [self needAccount];
                return;
            }
            NSMutableArray *packages = [NSMutableArray array], *names = [NSMutableArray array];
            for (NSDictionary *group in STNArr(d[@"package_groups"]))
                for (NSDictionary *p in STNArr(group[@"subs"]))
                    if (p[@"packageid"])
                    {
                        [packages addObject:p[@"packageid"]];
                        [names addObject:STPlain(p[@"option_text"])];
                    }
            if (!packages.count && [self.browse[@"packageid"] integerValue] > 0)
            {
                [packages addObject:self.browse[@"packageid"]];
                [names addObject:STMoney(self.browse)];
            }
            if (!packages.count)
            {
                STInfo(STText(@"Steam has no purchasable package for this game in your region. Free games "
                              @"can be acquired through the official store.",
                              @"Steam pro tuto hru v dané zemi nenabízí zakoupitelný balíček. Hry zdarma "
                              @"získáš v oficiálním obchodu."));
                return;
            }
            STChoose(self, STText(@"Select edition", @"Vyber edici"), names, ^(NSInteger i) {
                weak.busy = YES;
                STNHTTPTask *task =
                    [STServices addPackage:packages[(NSUInteger)i]
                                completion:^(id r, NSError *e) {
                                    weak.busy = NO;
                                    if (e)
                                        STInfo(e.localizedDescription);
                                    else
                                    {
                                        STCartController *cart =
                                            [[STCartController alloc] initWithStyle:UITableViewStyleGrouped];
                                        [weak.navigationController pushViewController:cart animated:YES];
                                    }
                                }];
                [weak.tasks addObject:task];
            });
        }
        return;
    }
    if (ip.section == 1)
    {
        if (ip.row == 0)
            STOpenText(self,self.title,STPlain(d[@"detailed_description"] ?: d[@"about_the_game"] ?: d[@"short_description"]));
        if (ip.row == 1)
        {
            NSMutableArray *parts = [NSMutableArray array];
            for (NSString *key in @[ @"pc_requirements", @"mac_requirements", @"linux_requirements" ])
            {
                NSDictionary *p = STNDict(d[key]);
                if (p.count)
                    [parts
                        addObject:[NSString
                                      stringWithFormat:@"%@\n%@\n%@",
                                                       [key isEqualToString:@"pc_requirements"] ? @"Windows"
                                                       : [key isEqualToString:@"mac_requirements"] ? @"macOS"
                                                                                                   : @"Linux",
                                                       STPlain(p[@"minimum"]), STPlain(p[@"recommended"])]];
            }
            STOpenText(self, STText(@"Requirements", @"Požadavky"), [parts componentsJoinedByString:@"\n\n"]);
        }
        if (ip.row == 2 || ip.row == 6)
        {
            NSMutableArray *choices = [NSMutableArray array], *tags = [NSMutableArray array];
            for (NSDictionary *tag in STNArr(self.browse[@"tags"]))
            {
                NSString *name =
                    STNStr(tag[@"name"])
                        ?: STNStr(STNDict([STData cached:@"tagNames"])[STNStr(tag[@"tagid"]) ?: @""]);
                if (!name.length && tag[@"tagid"])
                    name = [NSString stringWithFormat:@"Tag #%@", tag[@"tagid"]];
                if (name.length)
                {
                    [choices addObject:name];
                    [tags addObject:tag[@"tagid"] ?: @0];
                }
            }
            if (!choices.count)
            {
                for (NSDictionary *genre in STNArr(d[@"genres"]))
                {
                    [choices addObject:genre[@"description"] ?: @"Steam"];
                    [tags addObject:@0];
                }
            }
            if (!choices.count)
            {
                STInfo(STText(@"Tags are unavailable.", @"Tagy nejsou dostupné."));
                return;
            }
            STChoose(self, STText(@"Browse games", @"Procházet hry"), choices, ^(NSInteger i) {
                STGameListController *c = [[STGameListController alloc] initWithStyle:UITableViewStylePlain];
                c.mode = @"tag";
                c.title = choices[(NSUInteger)i];
                c.games = @[ @{@"tag" : tags[(NSUInteger)i], @"query" : choices[(NSUInteger)i]} ];
                [weak.navigationController pushViewController:c animated:YES];
            });
        }
        if (ip.row == 3)
            STOpenText(
                self, STText(@"Platforms", @"Platformy"),
                [NSString stringWithFormat:@"Windows: %@\nmacOS: %@\nLinux: %@",
                                           [STNDict(d[@"platforms"])[@"windows"] boolValue] ? @"✓" : @"—",
                                           [STNDict(d[@"platforms"])[@"mac"] boolValue] ? @"✓" : @"—",
                                           [STNDict(d[@"platforms"])[@"linux"] boolValue] ? @"✓" : @"—"]);
        if (ip.row == 4)
        {
            NSInteger deck = [STNDict(self.browse[@"platforms"])[@"steam_deck_compat_category"] integerValue];
            NSArray *deckNames = @[
                STText(@"Unknown", @"Neznámé"), STText(@"Unsupported", @"Nepodporováno"),
                STText(@"Playable", @"Hratelné"), STText(@"Verified", @"Ověřeno")
            ];
            STOpenText(self, STText(@"Controller support", @"Podpora ovladačů"),
                       [NSString stringWithFormat:@"%@\nSteam Deck: %@",
                                                  STNStr(d[@"controller_support"])
                                                      ?: STText(@"Controller support not specified",
                                                                @"Podpora ovladače není uvedena"),
                                                  deckNames[(NSUInteger)MAX(0, MIN(3, deck))]]);
        }
        if (ip.row == 5)
            STOpenText(
                self, STText(@"Release", @"Vydání"),
                [NSString stringWithFormat:@"%@\n%@\n%@", STNStr(STNDict(d[@"release_date"])[@"date"]) ?: @"",
                                           [STNArr(d[@"developers"]) componentsJoinedByString:@", "] ?: @"",
                                           [STNArr(d[@"publishers"]) componentsJoinedByString:@", "] ?: @""]);
        return;
    }
    if (ip.section == 2)
    {
        if (ip.row == 0)
            [self gallery];
        else
        {
            NSArray *movies = [self trailers];
            NSMutableArray *names = [NSMutableArray array], *urls = [NSMutableArray array];
            for (NSDictionary *m in movies)
            {
                [names addObject:m[@"name"]];
                [urls addObject:m[@"url"]];
            }
            if (!urls.count)
            {
                STInfo(STText(@"Steam has no MP4 trailer compatible with this device.",
                              @"Steam nemá MP4 trailer kompatibilní s tímto zařízením."));
                return;
            }
            STChoose(self, STText(@"Choose trailer", @"Vyber trailer"), names, ^(NSInteger i) {
                STVideoController *c = [STVideoController new];
                c.videoURL = urls[(NSUInteger)i];
                [weak.navigationController pushViewController:c animated:YES];
            });
        }
        return;
    }
    if (ip.section == 3)
    {
        if (ip.row == 0)
        {
            NSDictionary *q = self.reviewSummary;
            STOpenText(
                self, STText(@"Ratings", @"Hodnocení"),
                [NSString stringWithFormat:@"%@\n%@ %@\n%@ %@\n%@ %@", q[@"review_score_desc"] ?: @"",
                                           q[@"total_positive"] ?: @0, STText(@"positive", @"pozitivních"),
                                           q[@"total_negative"] ?: @0, STText(@"negative", @"negativních"),
                                           q[@"total_reviews"] ?: @0, STText(@"total", @"celkem")]);
        }
        if (ip.row == 1)
        {
            STReviewController *c = [[STReviewController alloc] initWithStyle:UITableViewStylePlain];
            c.appid = gid;
            [self.navigationController pushViewController:c animated:YES];
        }
        if (ip.row == 2 || ip.row == 3)
        {
            STListController *c = [[STListController alloc] initWithStyle:UITableViewStyleGrouped];
            c.mode = ip.row == 2 ? @"news" : @"achievements";
            c.game = self.game;
            c.title = ip.row == 2 ? STText(@"News", @"Novinky") : STText(@"Achievements", @"Achievementy");
            [self.navigationController pushViewController:c animated:YES];
        }
        return;
    }
    if (ip.section == 4)
    {
        if (ip.row == 0)
        {
            [STData toggleFavorite:gid];
            [t reloadData];
        }
        if (ip.row == 1)
        {
            STCollectionsController *c =
                [[STCollectionsController alloc] initWithStyle:UITableViewStyleGrouped];
            c.assignAppID = gid;
            [self.navigationController pushViewController:c animated:YES];
        }
        if (ip.row == 2)
            STPrompt(self, STText(@"Private note", @"Soukromá poznámka"),
                     [STData value:[@"note-" stringByAppendingString:gid] fallback:@""], YES,
                     ^(NSString *text) {
                         [STData setValue:text key:[@"note-" stringByAppendingString:gid]];
                         [weak.tableView reloadData];
                     });
        if (ip.row == 3)
        {
            if (self.details)
            {
                [STData cache:self.details key:[@"detail-" stringByAppendingString:gid]];
                STInfo(STText(@"Game details saved for offline use.",
                              @"Detail hry uložen pro offline použití."));
            }
            else
                STInfo(STText(@"Wait for the game details to load.", @"Počkej na načtení detailu hry."));
        }
    }
}
@end

@interface STReviewController ()
@property(nonatomic, strong) NSMutableArray *reviews;
@property(nonatomic, strong) NSMutableDictionary *filters;
@property(nonatomic, strong) NSDictionary *summary;
@property(nonatomic, strong) STNHTTPTask *task;
@property(nonatomic, copy) NSString *cursor;
@property(nonatomic, copy) NSString *message;
@property(nonatomic) BOOL more;
@property(nonatomic) BOOL loading;
@end
@implementation STReviewController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Reviews", @"Recenze");
    self.reviews = [NSMutableArray array];
    self.filters = [NSMutableDictionary dictionary];
    self.tableView.rowHeight = 112;
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Filters", @"Filtry")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(filter)];
    [[ALTheme shared] applyToTableView:self.tableView];
    [self load:NO];
}
- (void)dealloc
{
    [self.task cancel];
}
- (void)filter
{
    __weak STReviewController *weak = self;
    STChoose(self, STText(@"Review filters", @"Filtry recenzí"),
             @[
                 STText(@"All ratings", @"Všechna hodnocení"), STText(@"Recommended", @"Doporučují"),
                 STText(@"Not recommended", @"Nedoporučují"), STText(@"All languages", @"Všechny jazyky"),
                 STText(@"My language", @"Můj jazyk"), STText(@"Most helpful", @"Nejužitečnější"),
                 STText(@"Newest", @"Nejnovější"), STText(@"Recently updated", @"Nedávno upravené"),
                 STText(@"Longest playtime on this page", @"Nejvíce odehráno na této stránce")
             ],
             ^(NSInteger i) {
                 if (i < 3)
                     weak.filters[@"type"] = @(i);
                 if (i == 3 || i == 4)
                     weak.filters[@"allLanguages"] = @(i == 3);
                 if (i >= 5 && i <= 7)
                     weak.filters[@"sort"] = @(i - 5);
                 if (i == 8)
                 {
                     [weak.reviews sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                         return [STNDict(b[@"author"])[@"playtime_forever"]
                             compare:STNDict(a[@"author"])[@"playtime_forever"]];
                     }];
                     [weak.tableView reloadData];
                 }
                 else
                     [weak load:NO];
             });
}
- (void)load:(BOOL)append
{
    if (self.loading && append)
        return;
    self.loading = YES;
    [self.task cancel];
    if (!append)
    {
        [self.reviews removeAllObjects];
        self.cursor = nil;
    }
    self.message = STText(@"Loading reviews…", @"Načítání recenzí…");
    __weak STReviewController *weak = self;
    self.task = [STServices reviews:self.appid
                            filters:self.filters
                             cursor:self.cursor
                         completion:^(id raw, NSError *e) {
                             NSDictionary *r = STNDict(raw);
                             weak.loading = NO;
                             if (e)
                             {
                                 weak.message = e.localizedDescription;
                                 weak.more = NO;
                             }
                             else
                             {
                                 NSArray *a = STNArr(r[@"reviews"]) ?: @[];
                                 [weak.reviews addObjectsFromArray:a];
                                 weak.cursor = STNStr(r[@"cursor"]);
                                 weak.more = a.count == 30;
                                 weak.summary = STNDict(r[@"query_summary"]);
                                 weak.message =
                                     STText(@"No matching reviews.", @"Žádné odpovídající recenze.");
                             }
                             NSDictionary *q = weak.summary;
                             weak.tableView.tableHeaderView = [weak header:q];
                             [weak.tableView reloadData];
                         }];
    [self.tableView reloadData];
}
- (UIView *)header:(NSDictionary *)q
{
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 80)];
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, 8, v.bounds.size.width - 32, 40)];
    l.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    l.backgroundColor = [UIColor clearColor];
    l.textColor = [[ALTheme shared] primaryTextColor];
    l.font = [UIFont boldSystemFontOfSize:14];
    l.numberOfLines = 2;
    l.text = [NSString
        stringWithFormat:@"%@ · %@ %@", q[@"review_score_desc"] ?: STText(@"Reviews", @"Recenze"),
                         q[@"total_reviews"] ?: @(self.reviews.count), STText(@"reviews", @"recenzí")];
    [v addSubview:l];
    UIProgressView *bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    bar.frame = CGRectMake(16, 55, v.bounds.size.width - 32, 12);
    bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    double total = q[@"total_reviews"] ? [q[@"total_reviews"] doubleValue] : self.reviews.count;
    double positive = [q[@"total_positive"] doubleValue];
    if (!q[@"total_positive"])
        for (NSDictionary *r in self.reviews)
            if ([r[@"voted_up"] boolValue])
                positive++;
    bar.progress = total > 0 ? positive / total : 0;
    [v addSubview:bar];
    return v;
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return MAX((NSUInteger)1, self.reviews.count) + (self.more ? 1 : 0);
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    if (!self.reviews.count)
        return STRow(t, self.message, @"", NO);
    if ((NSUInteger)ip.row == self.reviews.count)
        return STRow(t, STText(@"Load more", @"Načíst další"), @"", YES);
    NSDictionary *r = self.reviews[(NSUInteger)ip.row];
    NSString *detail =
        [NSString stringWithFormat:@"%@ · %@ · %.1f h · %@ %@",
                                   [r[@"voted_up"] boolValue] ? STText(@"Recommended", @"Doporučuje")
                                                              : STText(@"Not recommended", @"Nedoporučuje"),
                                   STDate([r[@"timestamp_created"] doubleValue]),
                                   [STNDict(r[@"author"])[@"playtime_forever"] doubleValue] / 60.,
                                   r[@"votes_up"] ?: @0, STText(@"helpful", @"užitečných")];
    UITableViewCell *c = STRow(t, STPlain(r[@"review"]), detail, YES);
    c.textLabel.font = [UIFont systemFontOfSize:14];
    c.textLabel.numberOfLines = 3;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    if ((NSUInteger)ip.row >= self.reviews.count)
    {
        [self load:self.reviews.count > 0];
        return;
    }
    NSDictionary *r = self.reviews[(NSUInteger)ip.row];
    STOpenText(self, STText(@"Review", @"Recenze"), STPlain(r[@"review"]));
}
@end
