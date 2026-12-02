#import "STControllers.h"
#import "STScreens.h"
#import <QuartzCore/QuartzCore.h>

static NSString *STPersona(NSDictionary *p)
{
    NSInteger state = [p[@"persona_state"] integerValue];
    NSString *game = STNStr(p[@"game_extra_info"]);
    if (game.length)
        return game;
    NSArray *names = @[
        STText(@"Offline", @"Offline"), STText(@"Online", @"Online"), STText(@"Busy", @"Zaneprázdněn"),
        STText(@"Away", @"Pryč"), STText(@"Snooze", @"Neaktivní"),
        STText(@"Looking to trade", @"Chce obchodovat"), STText(@"Looking to play", @"Chce hrát")
    ];
    return names[(NSUInteger)MAX(0, MIN(6, state))];
}
static NSString *STAvatar(NSDictionary *p)
{
    NSString *url = STNStr(p[@"avatarFull"]) ?: STNStr(p[@"avatarMedium"]);
    if (url)
        return url;
    NSData *bytes = [ALUtils base64Decode:STNStr(p[@"sha_digest_avatar"]) ?: @""];
    NSString *hex = [ALHexString(bytes) lowercaseString];
    if (hex.length < 2)
        return nil;
    return [NSString stringWithFormat:@"https://avatars.steamstatic.com/%@_medium.jpg", hex];
}

@interface STFriendsController () <UISearchBarDelegate>
@property(nonatomic, strong) NSArray *people;
@property(nonatomic, strong) NSArray *filtered;
@property(nonatomic, strong) STNHTTPTask *task;
@property(nonatomic, strong) UISearchBar *search;
@property(nonatomic, copy) NSString *message;
@end
@implementation STFriendsController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Friends", @"Přátelé");
    self.tableView.rowHeight = 66;
    self.search = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    self.search.placeholder = STText(@"Filter friends", @"Filtrovat přátele");
    self.search.delegate = self;
    self.tableView.tableHeaderView = self.search;
    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                      target:self
                                                      action:@selector(reload)];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSearch
                                                      target:self
                                                      action:@selector(find)];
    [self reload];
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    [[ALTheme shared] applyToTableView:self.tableView];
    [[ALTheme shared] applyToSearchBar:self.search];
}
- (void)dealloc
{
    [self.task cancel];
}
- (void)reload
{
    [self.task cancel];
    self.message = STText(@"Loading friends…", @"Načítání přátel…");
    __weak STFriendsController *weak = self;
    self.task = [STServices friends:nil
                         completion:^(id a, NSError *e) {
                             weak.people = STNArr(a) ?: @[];
                             weak.message = e.localizedDescription
                                                ?: STText(@"No visible friends.", @"Žádní dostupní přátelé.");
                             [weak filter];
                         }];
    [self.tableView reloadData];
}
- (void)find
{
    __weak STFriendsController *weak = self;
    STPrompt(self,
             STText(@"SteamID, profile link or custom name", @"SteamID, odkaz nebo vlastní název profilu"),
             @"", NO, ^(NSString *s) {
                 STProfileScreen *c = [[STProfileScreen alloc] initWithStyle:UITableViewStyleGrouped];
                 c.identifier = s;
                 [weak.navigationController pushViewController:c animated:YES];
             });
}
- (void)filter
{
    NSMutableArray *a = [NSMutableArray array];
    for (NSDictionary *p in self.people)
        if (!self.search.text.length ||
            [STNStr(p[@"name"]) rangeOfString:self.search.text options:NSCaseInsensitiveSearch].location !=
                NSNotFound)
            [a addObject:p];
    self.filtered = [a sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        BOOL aa = [a[@"persona_state"] integerValue] > 0, bb = [b[@"persona_state"] integerValue] > 0;
        if (aa != bb)
            return aa ? NSOrderedAscending : NSOrderedDescending;
        return [STNStr(a[@"name"]) localizedCaseInsensitiveCompare:STNStr(b[@"name"])];
    }];
    [self.tableView reloadData];
}
- (void)searchBar:(UISearchBar *)s textDidChange:(NSString *)text
{
    [self filter];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)s
{
    [s resignFirstResponder];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return MAX((NSUInteger)1, self.filtered.count);
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    if (!self.filtered.count)
        return STRow(t, self.message, STText(@"Tap to retry", @"Klepni pro nový pokus"), YES);
    NSDictionary *p = self.filtered[(NSUInteger)ip.row];
    UITableViewCell *c = STRow(t, p[@"name"] ?: p[@"steamid"], STPersona(p), YES);
    STImageView *im = [[STImageView alloc] initWithFrame:CGRectMake(0, 0, 44, 44)];
    im.contentMode = UIViewContentModeScaleAspectFit;
    [im loadURL:STAvatar(p)];
    c.accessoryView = im;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    if (!self.filtered.count)
    {
        [self reload];
        return;
    }
    NSDictionary *p = self.filtered[(NSUInteger)ip.row];
    __weak STFriendsController *weak = self;
    STChoose(self, p[@"name"],
             @[
                 STText(@"Profile", @"Profil"), STText(@"Message", @"Napsat zprávu"),
                 STText(@"Compare libraries", @"Porovnat knihovny")
             ],
             ^(NSInteger i) {
                 if (i == 0)
                 {
                     STProfileScreen *c = [[STProfileScreen alloc] initWithStyle:UITableViewStyleGrouped];
                     c.identifier = STNStr(p[@"steamid"]);
                     [weak.navigationController pushViewController:c animated:YES];
                 }
                 if (i == 1)
                 {
                     STChatController *c = [STChatController new];
                     c.friendID = STNStr(p[@"steamid"]);
                     c.title = p[@"name"];
                     [weak.navigationController pushViewController:c animated:YES];
                 }
                 if (i == 2)
                 {
                     STListController *c = [[STListController alloc] initWithStyle:UITableViewStyleGrouped];
                     c.mode = @"compare";
                     c.steamid = STNStr(p[@"steamid"]);
                     [weak.navigationController pushViewController:c animated:YES];
                 }
             });
}
@end

@interface STProfileScreen ()
@property(nonatomic, strong) NSDictionary *profile;
@property(nonatomic, strong) NSDictionary *level;
@property(nonatomic, strong) NSMutableArray *tasks;
@property(nonatomic, copy) NSString *message;
@property(nonatomic, strong) STImageView *avatar;
@end
@implementation STProfileScreen
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.tasks = [NSMutableArray array];
    self.tableView.rowHeight = 65;
    self.title = STText(@"Profile", @"Profil");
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
    self.message = STText(@"Loading profile…", @"Načítání profilu…");
    __weak STProfileScreen *weak = self;
    [self.tasks addObject:[STServices profile:self.identifier
                                   completion:^(id raw, NSError *e) {
                                       weak.profile = e ? nil : STNDict(raw);
                                       weak.message = e.localizedDescription;
                                       weak.title =
                                           STNStr(weak.profile[@"steamID"]) ?: STText(@"Profile", @"Profil");
                                       [weak.tableView reloadData];
                                       if (weak.profile)
                                       {
                                           NSString *sid = STNStr(weak.profile[@"steamID64"]);
                                           STNHTTPTask *level = [STServices call:@"Player"
                                                                          method:@"GetSteamLevel"
                                                                          fields:@{@"steamid" : sid}
                                                                            auth:YES
                                                                           write:NO
                                                                      completion:^(id d, NSError *err) {
                                                                          weak.level = STNDict(d);
                                                                          [weak.tableView reloadData];
                                                                      }];
                                           [weak.tasks addObject:level];
                                       }
                                   }]];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return self.profile ? 9 : 1;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    if (!self.profile)
        return STRow(t, self.message, STText(@"Tap to retry", @"Klepni pro nový pokus"), YES);
    NSDictionary *p = self.profile;
    NSArray *titles = @[
        STNStr(p[@"steamID"]) ?: @"Steam", STText(@"About", @"O profilu"), STText(@"Badges", @"Odznaky"),
        STText(@"Game library", @"Knihovna her"), STText(@"Wishlist", @"Seznam přání"),
        STText(@"Profile comments", @"Komentáře na profilu"), STText(@"Send a message", @"Napsat zprávu"),
        STText(@"Compare libraries", @"Porovnat knihovny"),
        STText(@"Official Steam profile", @"Oficiální Steam profil")
    ];
    NSArray *details = @[
        STNStr(p[@"stateMessage"]) ?: @"", STPlain(p[@"summary"]),
        [NSString stringWithFormat:STText(@"Level %@", @"Úroveň %@"), self.level[@"player_level"] ?: @"—"],
        STNStr(p[@"privacyState"]) ?: @"", @"", @"", @"", @"", @""
    ];
    UITableViewCell *c = STRow(t, titles[(NSUInteger)ip.row], details[(NSUInteger)ip.row], YES);
    if (ip.row == 0)
    {
        STImageView *im = [[STImageView alloc] initWithFrame:CGRectMake(0, 0, 48, 48)];
        [im loadURL:STAvatar(p)];
        c.accessoryView = im;
    }
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    if (!self.profile)
    {
        [self reload];
        return;
    }
    NSString *sid = STNStr(self.profile[@"steamID64"]);
    if (ip.row == 0)
    {
        NSString *url = STAvatar(self.profile);
        if (url)
        {
            STGalleryController *c = [STGalleryController new];
            c.images = @[ url ];
            [self.navigationController pushViewController:c animated:YES];
        }
    }
    if (ip.row == 1)
        STOpenText(self, self.title, STPlain(self.profile[@"summary"]));
    if (ip.row == 2 || ip.row == 5 || ip.row == 7)
    {
        STListController *c = [[STListController alloc] initWithStyle:UITableViewStyleGrouped];
        c.steamid = sid;
        c.mode = ip.row == 2 ? @"badges" : ip.row == 5 ? @"comments" : @"compare";
        [self.navigationController pushViewController:c animated:YES];
    }
    if (ip.row == 3 || ip.row == 4)
    {
        STGameListController *c = [[STGameListController alloc] initWithStyle:UITableViewStylePlain];
        c.steamid = sid;
        c.mode = ip.row == 3 ? @"library" : @"wishlist";
        c.title = ip.row == 3 ? STText(@"Library", @"Knihovna") : STText(@"Wishlist", @"Seznam přání");
        [self.navigationController pushViewController:c animated:YES];
    }
    if (ip.row == 6)
    {
        STChatController *c = [STChatController new];
        c.friendID = sid;
        c.title = self.title;
        [self.navigationController pushViewController:c animated:YES];
    }
    if (ip.row == 8)
    {
        STLinkController *c = [STLinkController new];
        c.url = [NSString stringWithFormat:@"https://steamcommunity.com/profiles/%@/", sid];
        [self.navigationController pushViewController:c animated:YES];
    }
}
@end

@implementation STProfileController
- (void)viewWillAppear:(BOOL)a
{
    NSString *sid = [STAccounts active][@"steamid"];
    if (![self.identifier isEqualToString:sid])
    {
        self.identifier = sid;
        if (self.isViewLoaded)
            [self reload];
    }
    [super viewWillAppear:a];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Accounts", @"Účty")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(accounts)];
}
- (void)accounts
{
    [self.navigationController
        pushViewController:[[STAccountsController alloc] initWithStyle:UITableViewStyleGrouped]
                  animated:YES];
}
@end

@interface STListController ()
@property(nonatomic, strong) NSArray *items;
@property(nonatomic, strong) NSArray *visible;
@property(nonatomic, strong) STNHTTPTask *task;
@property(nonatomic, copy) NSString *message;
@property(nonatomic) NSInteger achievementFilter;
@property(nonatomic, strong) NSDictionary *summary;
@end
@implementation STListController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.tableView.rowHeight = 76;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:([self.mode isEqualToString:@"comments"] ? UIBarButtonSystemItemCompose
                                                                             : UIBarButtonSystemItemRefresh)
                             target:self
                             action:[self.mode isEqualToString:@"comments"] ? @selector(compose)
                                                                            : @selector(reload)];
    if ([self.mode isEqualToString:@"achievements"])
        self.navigationItem.leftBarButtonItem =
            [[UIBarButtonItem alloc] initWithTitle:STText(@"Filter", @"Filtr")
                                             style:UIBarButtonItemStyleBordered
                                            target:self
                                            action:@selector(filter)];
    [self reload];
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    [[ALTheme shared] applyToTableView:self.tableView];
}
- (void)dealloc
{
    [self.task cancel];
}
- (void)show:(NSArray *)a error:(NSError *)e
{
    self.items = a ?: @[];
    self.visible = self.items;
    self.message = e.localizedDescription ?: STText(@"Nothing to display.", @"Zatím zde nic není.");
    if ([self.mode isEqualToString:@"achievements"])
        [self applyFilter];
    [self.tableView reloadData];
}
- (void)reload
{
    [self.task cancel];
    self.message = STText(@"Loading…", @"Načítání…");
    NSString *sid = self.steamid ?: STSID();
    __weak STListController *weak = self;
    if ([self.mode isEqualToString:@"news"])
    {
        self.title = STText(@"News and patch notes", @"Novinky a patch notes");
        self.task = [STServices news:STID(self.game)
                          completion:^(id a, NSError *e) {
                              [weak show:STNArr(a) error:e];
                          }];
    }
    else if ([self.mode isEqualToString:@"activity"])
    {
        self.title = STText(@"Friends activity", @"Aktivita přátel");
        self.task = [STServices activity:^(id a, NSError *e) {
            [weak show:STNArr(a) error:e];
        }];
    }
    else if ([self.mode isEqualToString:@"achievements"])
    {
        self.title = STText(@"Achievements", @"Achievementy");
        self.task =
            [STServices achievements:STID(self.game)
                             steamid:sid
                          completion:^(id raw, NSError *e) {
                              NSDictionary *r = STNDict(raw);
                              weak.summary = r;
                              [weak show:STNArr(r[@"items"]) error:e];
                              weak.tableView.tableHeaderView = [weak
                                  statsHeader:[NSString stringWithFormat:@"%@ / %@", r[@"unlocked"] ?: @0,
                                                                         r[@"total"] ?: @0]
                                     progress:[r[@"total"] floatValue] > 0
                                                  ? [r[@"unlocked"] floatValue] / [r[@"total"] floatValue]
                                                  : 0];
                          }];
    }
    else if ([self.mode isEqualToString:@"badges"])
    {
        self.title = STText(@"Badges", @"Odznaky");
        self.task = [STServices call:@"Player"
                              method:@"GetBadges"
                              fields:@{@"steamid" : sid}
                                auth:YES
                               write:NO
                          completion:^(id raw, NSError *e) {
                              NSDictionary *r = STNDict(raw);
                              [weak show:STNArr(r[@"badges"]) error:e];
                          }];
    }
    else if ([self.mode isEqualToString:@"comments"])
    {
        self.title = STText(@"Profile comments", @"Komentáře na profilu");
        self.task = [STServices comments:sid
                              completion:^(id raw, NSError *e) {
                                  NSDictionary *r = STNDict(raw);
                                  weak.summary = r;
                                  [weak show:STNArr(r[@"comments"]) error:e];
                              }];
    }
    else if ([self.mode isEqualToString:@"groups"])
    {
        self.title = STText(@"Group chats", @"Skupinové chaty");
        self.task = [STServices call:@"ChatRoom"
                              method:@"GetMyChatRoomGroups"
                              fields:@{}
                                auth:YES
                               write:NO
                          completion:^(id raw, NSError *e) {
                              NSDictionary *r = STNDict(raw);
                              NSMutableArray *a = [NSMutableArray array];
                              for (NSDictionary *pair in STNArr(r[@"chat_room_groups"]))
                                  if (pair[@"group_summary"])
                                      [a addObject:pair[@"group_summary"]];
                              [weak show:a error:e];
                          }];
    }
    else if ([self.mode isEqualToString:@"rooms"])
    {
        self.title = self.game[@"chat_group_name"] ?: STText(@"Channels", @"Kanály");
        self.task = [STServices
                  call:@"ChatRoom"
                method:@"GetChatRoomGroupState"
                fields:@{@"chat_group_id" : self.game[@"chat_group_id"] ?: @"0"}
                  auth:YES
                 write:NO
            completion:^(id raw, NSError *e) {
                NSDictionary *r = STNDict(raw);
                [weak show:STNArr(STNDict(r[@"state"])[@"chat_rooms"]) ?: STNArr(weak.game[@"chat_rooms"])
                     error:e];
            }];
    }
    else if ([self.mode isEqualToString:@"sessions"])
    {
        self.title = STText(@"Messages", @"Zprávy");
        self.task = [STServices call:@"FriendMessages"
                              method:@"GetActiveMessageSessions"
                              fields:@{@"only_sessions_with_messages" : @YES}
                                auth:YES
                               write:NO
                          completion:^(id raw, NSError *e) {
                              NSDictionary *r = STNDict(raw);
                              [weak show:STNArr(r[@"message_sessions"]) error:e];
                          }];
    }
    else if ([self.mode isEqualToString:@"compare"])
    {
        self.title = STText(@"Games in common", @"Společné hry");
        self.task = [STServices library:nil
                             completion:^(id own, NSError *e) {
                                 if (e)
                                 {
                                     [weak show:nil error:e];
                                     return;
                                 }
                                 NSMutableSet *ids = [NSMutableSet set];
                                 for (NSDictionary *g in STNArr(own))
                                     [ids addObject:STID(g)];
                                 weak.task = [STServices library:sid
                                                      completion:^(id other, NSError *err) {
                                                          NSMutableArray *a = [NSMutableArray array];
                                                          for (NSDictionary *g in STNArr(other))
                                                              if ([ids containsObject:STID(g)])
                                                                  [a addObject:g];
                                                          [weak show:a error:err];
                                                      }];
                             }];
    }
    else
    {
        self.title = STText(@"Playtime statistics", @"Statistiky hraní");
        self.task = [STServices
               library:nil
            completion:^(id raw, NSError *e) {
                NSArray *a = [STNArr(raw)
                    sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                        return [b[@"playtime_forever"] compare:a[@"playtime_forever"]];
                    }];
                double minutes = 0, recent = 0;
                for (NSDictionary *g in a)
                {
                    minutes += [g[@"playtime_forever"] doubleValue];
                    recent += [g[@"playtime_2weeks"] doubleValue];
                }
                weak.tableView.tableHeaderView = [weak
                    statsHeader:[NSString
                                    stringWithFormat:STText(@"%lu games · %.1f h total · %.1f h / 2 weeks",
                                                            @"%lu her · %.1f h celkem · %.1f h / 2 týdny"),
                                                     (unsigned long)a.count, minutes / 60., recent / 60.]
                       progress:minutes > 0 ? recent / minutes : 0];
                [weak show:a error:e];
            }];
    }
    [self.tableView reloadData];
}
- (UIView *)statsHeader:(NSString *)text progress:(float)value
{
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 90)];
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16, 8, v.bounds.size.width - 32, 48)];
    l.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    l.text = text;
    l.font = [UIFont boldSystemFontOfSize:15];
    l.numberOfLines = 2;
    l.backgroundColor = [UIColor clearColor];
    l.textColor = [[ALTheme shared] primaryTextColor];
    [v addSubview:l];
    UIProgressView *p = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    p.frame = CGRectMake(16, 66, v.bounds.size.width - 32, 10);
    p.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    p.progress = MAX(0, MIN(1, value));
    [v addSubview:p];
    return v;
}
- (void)filter
{
    __weak STListController *weak = self;
    STChoose(self, STText(@"Achievements", @"Achievementy"),
             @[ STText(@"All", @"Všechny"), STText(@"Unlocked", @"Odemčené"), STText(@"Locked", @"Zamčené") ],
             ^(NSInteger i) {
                 weak.achievementFilter = i;
                 [weak applyFilter];
                 [weak.tableView reloadData];
             });
}
- (void)applyFilter
{
    NSMutableArray *a = [NSMutableArray array];
    for (NSDictionary *item in self.items)
        if (!self.achievementFilter || [item[@"unlocked"] boolValue] == (self.achievementFilter == 1))
            [a addObject:item];
    self.visible = a;
}
- (void)compose
{
    if (![self.summary[@"can_post"] boolValue])
    {
        STInfo(STText(@"Steam does not allow this account to comment on this profile.",
                      @"Steam tomuto účtu neumožňuje komentovat daný profil."));
        return;
    }
    __weak STListController *weak = self;
    NSString *draftKey = [@"comment-draft-" stringByAppendingString:self.steamid ?: STSID()];
    STPrompt(self, STText(@"Public profile comment", @"Veřejný komentář na profilu"),
             [STData value:draftKey fallback:@""], YES, ^(NSString *text) {
                 if (![text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                          .length)
                     return;
                 [STData setValue:text key:draftKey];
                 weak.task = [STServices postComment:text
                                             steamid:weak.steamid ?: STSID()
                                          completion:^(id r, NSError *e) {
                                              if (e)
                                                  STInfo(e.localizedDescription);
                                              else
                                              {
                                                  if ([[STData value:draftKey
                                                            fallback:@""] isEqualToString:text])
                                                      [STData setValue:nil key:draftKey];
                                                  [weak reload];
                                              }
                                          }];
             });
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return MAX((NSUInteger)1, self.visible.count);
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    if (!self.visible.count)
        return STRow(t, self.message, STText(@"Tap to refresh", @"Klepni pro obnovení"), YES);
    NSDictionary *r = self.visible[(NSUInteger)ip.row];
    NSString *title = r[@"title"] ?: r[@"name"] ?: @"Steam", *detail = @"";
    if ([self.mode isEqualToString:@"news"])
    {
        detail =
            [NSString stringWithFormat:@"%@ · %@", STDate([r[@"date"] doubleValue]), STPlain(r[@"contents"])];
    }
    else if ([self.mode isEqualToString:@"activity"])
    {
        detail = r[@"text"] ?: @"";
    }
    else if ([self.mode isEqualToString:@"achievements"])
    {
        title = r[@"localized_name"] ?: r[@"internal_name"] ?: @"Achievement";
        detail = [NSString stringWithFormat:@"%@ · %@\n%@",
                                            [r[@"unlocked"] boolValue] ? STText(@"Unlocked", @"Odemčeno")
                                                                       : STText(@"Locked", @"Zamčeno"),
                                            STDate([r[@"unlock_time"] doubleValue]),
                                            STNStr(r[@"localized_desc"]) ?: @""];
    }
    else if ([self.mode isEqualToString:@"badges"])
    {
        title = [NSString stringWithFormat:STText(@"Badge %@ · level %@", @"Odznak %@ · úroveň %@"),
                                           r[@"badgeid"] ?: @0, r[@"level"] ?: @0];
        detail = [NSString
            stringWithFormat:@"%@ XP · %@", r[@"xp"] ?: @0, STDate([r[@"completion_time"] doubleValue])];
    }
    else if ([self.mode isEqualToString:@"comments"])
    {
        title = STPlain(r[@"text"]);
        detail = [NSString
            stringWithFormat:@"%@ · %@", r[@"steamid"] ?: @"", STDate([r[@"timestamp"] doubleValue])];
    }
    else if ([self.mode isEqualToString:@"groups"])
    {
        title = r[@"chat_group_name"] ?: @"Steam";
        detail = [NSString stringWithFormat:STText(@"%@ members online", @"%@ členů online"),
                                            r[@"active_member_count"] ?: @0];
    }
    else if ([self.mode isEqualToString:@"rooms"])
    {
        title = r[@"chat_name"] ?: @"Chat";
        detail = STPlain(r[@"last_message"]);
    }
    else if ([self.mode isEqualToString:@"sessions"])
    {
        title = STSIDFromAccount(r[@"accountid_friend"]);
        detail = [NSString stringWithFormat:STText(@"%@ unread · %@", @"%@ nepřečtených · %@"),
                                            r[@"unread_message_count"] ?: @0,
                                            STDate([r[@"last_message"] doubleValue])];
    }
    else
    {
        title = r[@"name"] ?: STID(r);
        detail = [NSString
            stringWithFormat:STText(@"%.1f h total · %.1f h / 2 weeks", @"%.1f h celkem · %.1f h / 2 týdny"),
                             [r[@"playtime_forever"] doubleValue] / 60.,
                             [r[@"playtime_2weeks"] doubleValue] / 60.];
    }
    UITableViewCell *c = STRow(t, title, detail, YES);
    if ([self.mode isEqualToString:@"achievements"])
    {
        STImageView *im = [[STImageView alloc] initWithFrame:CGRectMake(0, 0, 44, 44)];
        [im loadURL:[r[@"unlocked"] boolValue] ? r[@"icon"] : r[@"icon_gray"]];
        c.accessoryView = im;
    }
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    if (!self.visible.count)
    {
        [self reload];
        return;
    }
    NSDictionary *r = self.visible[(NSUInteger)ip.row];
    if ([self.mode isEqualToString:@"groups"])
    {
        STListController *c = [[STListController alloc] initWithStyle:UITableViewStyleGrouped];
        c.mode = @"rooms";
        c.game = r;
        [self.navigationController pushViewController:c animated:YES];
    }
    else if ([self.mode isEqualToString:@"rooms"] || [self.mode isEqualToString:@"sessions"])
    {
        STChatController *c = [STChatController new];
        if ([self.mode isEqualToString:@"rooms"])
        {
            c.groupID = STNStr(self.game[@"chat_group_id"]);
            c.roomID = STNStr(r[@"chat_id"]);
            c.title = r[@"chat_name"];
        }
        else
            c.friendID = STSIDFromAccount(r[@"accountid_friend"]);
        [self.navigationController pushViewController:c animated:YES];
    }
    else if ([self.mode isEqualToString:@"stats"] || [self.mode isEqualToString:@"compare"])
        STOpenGame(self, r);
    else
        STOpenText(self,STNStr(r[@"title"]) ?: STNStr(r[@"localized_name"]) ?: self.title,STPlain(r[@"contents"] ?: r[@"text"] ?: r[@"localized_desc"] ?: r[@"name"] ?: @""));
}
@end

@interface STChatController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UIView *composer;
@property(nonatomic, strong) UITextField *field;
@property(nonatomic, strong) UIButton *sendButton;
@property(nonatomic, strong) NSArray *messages;
@property(nonatomic, strong) STNHTTPTask *readTask;
@property(nonatomic, strong) STNHTTPTask *writeTask;
@property(nonatomic, strong) NSTimer *timer;
@property(nonatomic, copy) NSString *account;
@property(nonatomic, copy) NSString *message;
@property(nonatomic) BOOL reading;
@property(nonatomic) BOOL sending;
@property(nonatomic) CGFloat keyboardHeight;
@end
@implementation STChatController
- (NSString *)draftKey
{
    return [NSString stringWithFormat:@"draft-%@-%@", self.friendID ?: self.groupID, self.roomID ?: @""];
}
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.account = STSID();
    if (!self.title)
        self.title = STText(@"Messages", @"Zprávy");
    self.view.backgroundColor = [[ALTheme shared] backgroundColor];
    self.table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    self.table.dataSource = self;
    self.table.delegate = self;
    [[ALTheme shared] applyToTableView:self.table];
    [self.view addSubview:self.table];
    self.composer = [UIView new];
    self.composer.backgroundColor = [[ALTheme shared] cardColor];
    [self.view addSubview:self.composer];
    self.field = [[UITextField alloc] init];
    self.field.borderStyle = UITextBorderStyleRoundedRect;
    self.field.placeholder = STText(@"Message", @"Zpráva");
    self.field.delegate = self;
    self.field.keyboardAppearance =
        [ALTheme shared].isDark ? UIKeyboardAppearanceAlert : UIKeyboardAppearanceDefault;
    self.field.text = [STData value:self.draftKey fallback:@""];
    [self.composer addSubview:self.field];
    self.sendButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.sendButton setTitle:STText(@"Send", @"Odeslat") forState:UIControlStateNormal];
    [self.sendButton setTitleColor:[[ALTheme shared] accentColor] forState:UIControlStateNormal];
    [self.sendButton setBackgroundImage:[[ALTheme shared] buttonImageHighlighted:NO]
                               forState:UIControlStateNormal];
    [self.sendButton addTarget:self action:@selector(send) forControlEvents:UIControlEventTouchUpInside];
    [self.composer addSubview:self.sendButton];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                      target:self
                                                      action:@selector(reload)];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboard:)
                                                 name:UIKeyboardWillChangeFrameNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(background)
                                                 name:UIApplicationDidEnterBackgroundNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(foreground)
                                                 name:UIApplicationDidBecomeActiveNotification
                                               object:nil];
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    [self reload];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:5
                                                  target:self
                                                selector:@selector(reload)
                                                userInfo:nil
                                                 repeats:YES];
}
- (void)viewWillDisappear:(BOOL)a
{
    [super viewWillDisappear:a];
    [self.timer invalidate];
    self.timer = nil;
    [self.readTask cancel];
    self.reading = NO;
    if ([self.account isEqualToString:STSID()])
        [STData setValue:self.field.text key:self.draftKey];
}
- (void)foreground
{
    if (self.isViewLoaded && self.view.window && self.navigationController.topViewController == self &&
        !self.timer)
    {
        [self reload];
        self.timer = [NSTimer scheduledTimerWithTimeInterval:5
                                                      target:self
                                                    selector:@selector(reload)
                                                    userInfo:nil
                                                     repeats:YES];
    }
}
- (void)background
{
    [self.timer invalidate];
    self.timer = nil;
    if ([self.account isEqualToString:STSID()])
        [STData setValue:self.field.text key:self.draftKey];
}
- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height - self.keyboardHeight;
    self.table.frame = CGRectMake(0, 0, w, MAX(0, h - 48));
    self.composer.frame = CGRectMake(0, MAX(0, h - 48), w, 48);
    self.field.frame = CGRectMake(8, 8, MAX(80, w - 106), 32);
    self.sendButton.frame = CGRectMake(w - 90, 7, 82, 34);
}
- (void)keyboard:(NSNotification *)n
{
    CGRect end = [n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect local = [self.view convertRect:end fromView:nil];
    CGRect intersection = CGRectIntersection(self.view.bounds, local);
    self.keyboardHeight = CGRectIsNull(intersection) ? 0 : intersection.size.height;
    [self.view setNeedsLayout];
}
- (void)dealloc
{
    [self.timer invalidate];
    [self.readTask cancel];
    [self.writeTask cancel];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)reload
{
    if (self.reading || self.sending || ![self.account isEqualToString:STSID()])
        return;
    self.reading = YES;
    __weak STChatController *weak = self;
    STResult done = ^(id raw, NSError *e) {
        STChatController *self = weak;
        if (!self)
            return;
        self.reading = NO;
        if (![self.account isEqualToString:STSID()])
            return;
        NSDictionary *r = STNDict(raw);
        if (e)
        {
            self.message = e.localizedDescription;
        }
        else
        {
            self.messages = [STNArr(r[@"messages"])
                sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                    double at = [a[@"timestamp"] ?: a[@"server_timestamp"] doubleValue],
                           bt = [b[@"timestamp"] ?: b[@"server_timestamp"] doubleValue];
                    return at < bt   ? NSOrderedAscending
                           : at > bt ? NSOrderedDescending
                                     : [a[@"ordinal"] compare:b[@"ordinal"]];
                }];
            self.message = STText(@"No messages yet.", @"Zatím žádné zprávy.");
        }
        BOOL bottom =
            self.table.contentOffset.y + self.table.bounds.size.height >= self.table.contentSize.height - 70;
        [self.table reloadData];
        if (bottom && self.messages.count)
            [self.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:(NSInteger)self.messages.count - 1
                                                                  inSection:0]
                              atScrollPosition:UITableViewScrollPositionBottom
                                      animated:NO];
    };
    self.readTask = self.groupID.length
                        ? [STServices groupMessages:self.groupID room:self.roomID completion:done]
                        : [STServices messages:self.friendID completion:done];
}
- (void)send
{
    NSString *text =
        [self.field.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!text.length || self.sending)
        return;
    if (text.length > 4000)
    {
        STInfo(STText(@"Message is too long (maximum 4000 characters).",
                      @"Zpráva je příliš dlouhá (nejvýše 4000 znaků)."));
        return;
    }
    if (![self.account isEqualToString:STSID()])
    {
        STInfo(STText(@"Account changed. Reopen this chat.", @"Účet se změnil. Otevři chat znovu."));
        return;
    }
    self.sending = YES;
    self.sendButton.enabled = NO;
    NSString *original = [text copy];
    __weak STChatController *weak = self;
    STResult done = ^(id raw, NSError *e) {
        STChatController *self = weak;
        if (!self)
            return;
        self.sending = NO;
        self.sendButton.enabled = YES;
        NSDictionary *r = STNDict(raw);
        if (!e && [r[@"server_timestamp"] doubleValue] <= 0)
            e = ALMakeError(-26, STText(@"Steam did not confirm this message. Your draft is kept.",
                                        @"Steam zprávu nepotvrdil. Koncept zůstává uložený."));
        if (e)
        {
            STInfo(e.localizedDescription);
            return;
        }
        if ([[self.field.text
                stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                isEqualToString:original])
            self.field.text = @"";
        [STData setValue:self.field.text key:self.draftKey];
        [self reload];
    };
    self.writeTask = self.groupID.length
                         ? [STServices send:text group:self.groupID room:self.roomID completion:done]
                         : [STServices send:text to:self.friendID completion:done];
}
- (BOOL)textFieldShouldReturn:(UITextField *)f
{
    [self send];
    return NO;
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return MAX((NSUInteger)1, self.messages.count);
}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)ip
{
    if (!self.messages.count)
        return 100;
    NSDictionary *m = self.messages[(NSUInteger)ip.row];
    NSString *text = STNStr(m[@"message"]) ?: @"";
    CGSize size = [text sizeWithFont:[UIFont systemFontOfSize:15]
                   constrainedToSize:CGSizeMake(MAX(100, t.bounds.size.width * .75 - 28), CGFLOAT_MAX)
                       lineBreakMode:UILineBreakModeWordWrap];
    return MAX(62, MIN(500, size.height + 42));
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    if (!self.messages.count)
        return STRow(t, self.message ?: STText(@"Loading…", @"Načítání…"), @"", NO);
    NSDictionary *m = self.messages[(NSUInteger)ip.row];
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"bubble"];
    if (!c)
        c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"bubble"];
    for (UIView *v in [c.contentView.subviews copy])
        [v removeFromSuperview];
    c.backgroundColor = [[ALTheme shared] backgroundColor];
    NSString *sender = STSIDFromAccount(m[@"accountid"] ?: m[@"sender"]);
    BOOL own = [sender isEqualToString:STSID()];
    CGFloat width = MIN(t.bounds.size.width * .78, 650),
            height = [self tableView:t heightForRowAtIndexPath:ip] - 20;
    UIView *bubble = [[UIView alloc]
        initWithFrame:CGRectMake(own ? t.bounds.size.width - width - 12 : 12, 6, width, height)];
    bubble.layer.cornerRadius = 10;
    bubble.backgroundColor =
        own ? [UIColor colorWithRed:.16 green:.36 blue:.53 alpha:1] : [[ALTheme shared] cardColor];
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectInset(bubble.bounds, 12, 8)];
    l.backgroundColor = [UIColor clearColor];
    l.textColor = own ? [UIColor whiteColor] : [[ALTheme shared] primaryTextColor];
    l.font = [UIFont systemFontOfSize:15];
    l.numberOfLines = 0;
    l.text = STNStr(m[@"message"]);
    [bubble addSubview:l];
    [c.contentView addSubview:bubble];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    return c;
}
@end

@interface STCartController ()
@property(nonatomic, strong) NSArray *lines;
@property(nonatomic, strong) NSDictionary *cart;
@property(nonatomic, strong) NSMutableDictionary *metadata;
@property(nonatomic, strong) STNHTTPTask *task;
@property(nonatomic, copy) NSString *message;
@end
@implementation STCartController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Steam cart", @"Košík Steam");
    self.tableView.rowHeight = 72;
    self.metadata = [NSMutableDictionary dictionary];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Checkout", @"Dokončit")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(checkout)];
    self.navigationItem.leftBarButtonItem = self.editButtonItem;
    [self reload];
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    [[ALTheme shared] applyToTableView:self.tableView];
}
- (void)dealloc
{
    [self.task cancel];
}
- (void)reload
{
    __weak STCartController *weak = self;
    [self.task cancel];
    self.message = STText(@"Loading cart…", @"Načítání košíku…");
    self.task = [STServices cart:^(id raw, NSError *e) {
        NSDictionary *r = STNDict(raw);
        weak.cart = STNDict(r[@"cart"]);
        weak.lines = STNArr(weak.cart[@"line_items"]) ?: @[];
        weak.message =
            e.localizedDescription ?: STText(@"Your Steam cart is empty.", @"Košík Steam je prázdný.");
        [weak.tableView reloadData];
        NSMutableArray *ids = [NSMutableArray array];
        for (NSDictionary *line in weak.lines)
            if (line[@"packageid"])
                [ids addObject:@{@"packageid" : line[@"packageid"]}];
            else if (line[@"bundleid"])
                [ids addObject:@{@"bundleid" : line[@"bundleid"]}];
        if (ids.count)
            weak.task = [STServices catalog:ids
                                 completion:^(id value, NSError *error) {
                                     for (NSDictionary *item in STNArr(value))
                                         weak.metadata[STNStr(item[@"id"]) ?: @""] = item;
                                     [weak.tableView reloadData];
                                 }];
    }];
    [self.tableView reloadData];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s
{
    return [NSString stringWithFormat:STText(@"Subtotal: %@. Complete payment only on the official Steam "
                                             @"website. No purchase is made by adding an item.",
                                             @"Mezisoučet: %@. Platbu dokonči pouze na oficiálním webu "
                                             @"Steam. Přidání položky neprovede nákup."),
                                      STNStr(STNDict(self.cart[@"subtotal"])[@"formatted_amount"]) ?: @"—"];
}
- (UIView *)tableView:(UITableView *)t viewForFooterInSection:(NSInteger)s
{
    return STFeatureFooter(t, [self tableView:t titleForFooterInSection:s]);
}
- (CGFloat)tableView:(UITableView *)t heightForFooterInSection:(NSInteger)s
{
    return STFeatureFooterHeight(t, [self tableView:t titleForFooterInSection:s]);
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return MAX((NSUInteger)1, self.lines.count);
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    if (!self.lines.count)
        return STRow(t, self.message, @"", YES);
    NSDictionary *line = self.lines[(NSUInteger)ip.row];
    NSString *key = STNStr(line[@"packageid"]) ?: STNStr(line[@"bundleid"]);
    NSDictionary *meta = self.metadata[key];
    NSString *name = STNStr(meta[@"name"]) ?: [NSString stringWithFormat:@"Steam #%@", key];
    NSString *price = STNStr(STNDict(line[@"price_when_added"])[@"formatted_amount"]) ?: STMoney(meta);
    return STRow(t, name, price, YES);
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip
{
    return (NSUInteger)ip.row < self.lines.count;
}
- (void)tableView:(UITableView *)t
    commitEditingStyle:(UITableViewCellEditingStyle)s
     forRowAtIndexPath:(NSIndexPath *)ip
{
    if (s != UITableViewCellEditingStyleDelete)
        return;
    NSDictionary *line = self.lines[(NSUInteger)ip.row];
    __weak STCartController *weak = self;
    self.task = [STServices removeCartLine:STNStr(line[@"line_item_id"])
                                completion:^(id r, NSError *e) {
                                    if (e)
                                        STInfo(e.localizedDescription);
                                    else
                                        [weak reload];
                                }];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    if (!self.lines.count)
        [self reload];
    else
        [self checkout];
}
- (void)checkout
{
    STLinkController *c = [STLinkController new];
    c.url = @"https://store.steampowered.com/cart/";
    [self.navigationController pushViewController:c animated:YES];
}
@end
