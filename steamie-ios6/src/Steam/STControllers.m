#import "STControllers.h"
#import "ALTheme.h"
#import "STScreens.h"
#import "STSteam.h"
#import "STWidgets.h"
#include "qrcodegen.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>

static void STAlert(NSString *s)
{
    [ALUtils alertWithTitle:@"Steamie" message:s];
}
static void STPush(UIViewController *from, UIViewController *to)
{
    [from.navigationController pushViewController:to animated:YES];
}
static UITableViewCell *STCell(UITableView *table, NSString *title, NSString *detail)
{
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"text"];
    if (!cell)
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"text"];
    [[ALTheme shared] styleCell:cell];
    cell.textLabel.text = title;
    cell.detailTextLabel.text = detail;
    cell.detailTextLabel.numberOfLines = 2;
    cell.textLabel.numberOfLines = 2;
    cell.imageView.image = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.accessoryView = nil;
    return cell;
}
static void STThemeTable(UITableViewController *c)
{
    [[ALTheme shared] applyToTableView:c.tableView];
    [[ALTheme shared] applyToNavigationBar:c.navigationController.navigationBar];
}
static void STAccountsPush(UIViewController *vc)
{
    STPush(vc, [[STAccountsController alloc] initWithStyle:UITableViewStyleGrouped]);
}
// UIKit's grouped footer has a white embossed shadow on iOS 6. Draw our own readable footer in either theme.
static CGFloat STFooterWidth(UITableView *table)
{
    return MAX(100, MIN(620, table.bounds.size.width - 48));
}
static CGFloat STFooterHeight(UITableView *table, NSString *text)
{
    CGSize size = [text sizeWithFont:[UIFont systemFontOfSize:13]
                   constrainedToSize:CGSizeMake(STFooterWidth(table), CGFLOAT_MAX)
                       lineBreakMode:UILineBreakModeWordWrap];
    return ceil(size.height) + 28;
}
@interface STFooterPanel : UIView
@property(nonatomic, strong) UILabel *textLabel;
@end
@implementation STFooterPanel
- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat width = MAX(100, MIN(620, self.bounds.size.width - 48));
    self.textLabel.frame =
        CGRectMake((self.bounds.size.width - width) / 2, 10, width, MAX(0, self.bounds.size.height - 20));
}
@end
static UIView *STFooter(UITableView *table, NSString *text)
{
    STFooterPanel *panel = [[STFooterPanel alloc]
        initWithFrame:CGRectMake(0, 0, table.bounds.size.width, STFooterHeight(table, text))];
    panel.backgroundColor = [UIColor clearColor];
    panel.textLabel = [[UILabel alloc] init];
    panel.textLabel.text = text;
    panel.textLabel.numberOfLines = 0;
    panel.textLabel.font = [UIFont systemFontOfSize:13];
    panel.textLabel.textColor = [[ALTheme shared] secondaryTextColor];
    panel.textLabel.backgroundColor = [UIColor clearColor];
    panel.textLabel.shadowColor = nil;
    panel.textLabel.textAlignment = UITextAlignmentLeft;
    [panel addSubview:panel.textLabel];
    return panel;
}
@interface STLoginController ()
@property(nonatomic, strong) UIImageView *qr;
@property(nonatomic, strong) UILabel *status;
@property(nonatomic, strong) UIButton *retry;
@property(nonatomic, strong) NSTimer *timer;
@property(nonatomic, strong) STNHTTPTask *task;
@property(nonatomic, strong) NSDictionary *login;
@property(nonatomic) NSTimeInterval expires;
@property(nonatomic) BOOL busy;
@property(nonatomic) NSUInteger generation;
@end
@implementation STLoginController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Sign in", @"Přihlášení");
    self.view.backgroundColor = [[ALTheme shared] backgroundColor];
    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                      target:self
                                                      action:@selector(close)];
    self.qr = [UIImageView new];
    self.qr.contentMode = UIViewContentModeScaleAspectFit;
    self.qr.backgroundColor = [UIColor whiteColor];
    [self.view addSubview:self.qr];
    self.status = [UILabel new];
    self.status.numberOfLines = 0;
    self.status.textAlignment = UITextAlignmentCenter;
    self.status.font = [UIFont systemFontOfSize:15];
    self.status.textColor = [[ALTheme shared] primaryTextColor];
    self.status.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.status];
    self.retry = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.retry setTitle:STText(@"New QR code", @"Nový QR kód") forState:UIControlStateNormal];
    [self.retry setTitleColor:[[ALTheme shared] primaryTextColor] forState:UIControlStateNormal];
    [self.retry setBackgroundImage:[[ALTheme shared] buttonImageHighlighted:NO]
                          forState:UIControlStateNormal];
    [self.retry addTarget:self action:@selector(begin) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.retry];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(background)
                                                 name:UIApplicationDidEnterBackgroundNotification
                                               object:nil];
    [self begin];
}
- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height,
            side = MAX(100, MIN(240, MIN(w - 40, h - 170)));
    self.qr.frame = CGRectMake((w - side) / 2, 15, side, side);
    self.status.frame = CGRectMake(20, side + 26, w - 40, 90);
    self.retry.frame = CGRectMake((w - 200) / 2, side + 120, 200, 37);
}
- (void)stop
{
    self.generation++;
    [self.timer invalidate];
    self.timer = nil;
    [self.task cancel];
    self.task = nil;
    self.busy = NO;
}
- (void)background
{
    [self stop];
    self.status.text = STText(@"Sign-in paused. Tap New QR code when you return.",
                              @"Přihlášení pozastaveno. Po návratu klepni na Nový QR kód.");
    self.retry.enabled = YES;
}
- (void)close
{
    [self stop];
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)viewWillDisappear:(BOOL)a
{
    [super viewWillDisappear:a];
    [self stop];
}
- (void)dealloc
{
    [self.timer invalidate];
    [self.task cancel];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)showQR:(NSString *)url
{
    uint8_t temp[qrcodegen_BUFFER_LEN_MAX], qr[qrcodegen_BUFFER_LEN_MAX];
    if (!qrcodegen_encodeText([url UTF8String], temp, qr, qrcodegen_Ecc_MEDIUM, 1, 20, qrcodegen_Mask_AUTO,
                              true))
    {
        self.status.text = STText(@"Could not create QR code.", @"QR kód se nepodařilo vytvořit.");
        return;
    }
    int n = qrcodegen_getSize(qr), scale = 5, side = (n + 8) * scale;
    UIGraphicsBeginImageContext(CGSizeMake(side, side));
    [[UIColor whiteColor] setFill];
    UIRectFill(CGRectMake(0, 0, side, side));
    [[UIColor blackColor] setFill];
    for (int y = 0; y < n; y++)
        for (int x = 0; x < n; x++)
            if (qrcodegen_getModule(qr, x, y))
                UIRectFill(CGRectMake((x + 4) * scale, (y + 4) * scale, scale, scale));
    self.qr.image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    self.qr.layer.magnificationFilter = kCAFilterNearest;
}
- (void)begin
{
    [self stop];
    NSUInteger gen = self.generation;
    self.retry.enabled = NO;
    self.qr.image = nil;
    self.status.text = STText(@"Connecting to Steam…", @"Připojování ke Steamu…");
    __weak STLoginController *weak = self;
    self.task = [STAPI
              auth:@"BeginAuthSessionViaQR"
            fields:@{
                @"platform_type" : @3,
                @"device_friendly_name" : @"Steamie for iOS",
                @"website_id" : @"Mobile",
                @"device_details" : @{
                    @"device_friendly_name" : @"Steamie for iOS",
                    @"platform_type" : @3,
                    @"os_type" : @(-500),
                    @"gaming_device_type" : @528
                }
            }
        completion:^(id raw, NSError *e) {
            NSDictionary *r = STNDict(raw);
            STLoginController *self = weak;
            if (!self || self.generation != gen)
                return;
            self.retry.enabled = YES;
            if (e || ![r[@"challenge_url"] length] || !r[@"client_id"] || ![r[@"request_id"] length])
            {
                self.status.text =
                    e.localizedDescription
                        ?: STText(@"Steam did not return a login code.", @"Steam nevrátil přihlašovací kód.");
                return;
            }
            self.login = r;
            self.expires = [[NSDate date] timeIntervalSince1970] + 120;
            [self showQR:r[@"challenge_url"]];
            self.status.text = STText(
                @"Scan this QR code in Steam Guard on your other phone, then approve Steamie. No password is "
                @"stored.",
                @"Na druhém telefonu naskenuj QR kód ve Steam Guardu a potvrď Steamie. Heslo se neukládá.");
            self.timer = [NSTimer scheduledTimerWithTimeInterval:MAX(3, [r[@"interval"] doubleValue])
                                                          target:self
                                                        selector:@selector(poll)
                                                        userInfo:nil
                                                         repeats:YES];
        }];
}
- (void)poll
{
    if (self.busy)
        return;
    if ([[NSDate date] timeIntervalSince1970] > self.expires)
    {
        [self stop];
        self.status.text =
            STText(@"This QR code expired. Request a new one.", @"QR kód vypršel. Vytvoř nový.");
        return;
    }
    self.busy = YES;
    NSUInteger gen = self.generation;
    __weak STLoginController *weak = self;
    self.task =
        [STAPI auth:@"PollAuthSessionStatus"
                fields:@{@"client_id" : self.login[@"client_id"], @"request_id" : self.login[@"request_id"]}
            completion:^(id raw, NSError *e) {
                NSDictionary *r = STNDict(raw);
                STLoginController *self = weak;
                if (!self || self.generation != gen)
                    return;
                self.busy = NO;
                if (e)
                {
                    [self stop];
                    self.status.text = e.localizedDescription;
                    return;
                }
                if (r[@"new_client_id"])
                {
                    NSMutableDictionary *next = [self.login mutableCopy];
                    next[@"client_id"] = r[@"new_client_id"];
                    self.login = next;
                }
                if ([r[@"new_challenge_url"] length])
                    [self showQR:r[@"new_challenge_url"]];
                if ([r[@"refresh_token"] length])
                {
                    NSError *save = nil;
                    if ([STAccounts saveLogin:r error:&save])
                        [self close];
                    else
                    {
                        [self stop];
                        self.status.text = save.localizedDescription;
                    }
                }
                else if ([r[@"had_remote_interaction"] boolValue])
                    self.status.text = STText(@"Code scanned. Confirm the sign-in in Steam Guard.",
                                              @"Kód načten. Potvrď přihlášení ve Steam Guardu.");
            }];
}
@end

@implementation STAccountsController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Accounts", @"Účty");
    self.navigationItem.rightBarButtonItem = self.editButtonItem;
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(changed)
                                                 name:@"SteamAccountChanged"
                                               object:nil];
}
- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)changed
{
    [self.tableView reloadData];
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    STThemeTable(self);
    [self.tableView reloadData];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return [STAccounts all].count + 1;
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s
{
    return STText(@"Logins are stored in this device’s keychain. Removing an account signs it out here only.",
                  @"Přihlášení se ukládají do klíčenky zařízení. Odebrání účtu jej odhlásí pouze tady.");
}
- (UIView *)tableView:(UITableView *)t viewForFooterInSection:(NSInteger)s
{
    return STFooter(t, [self tableView:t titleForFooterInSection:s]);
}
- (CGFloat)tableView:(UITableView *)t heightForFooterInSection:(NSInteger)s
{
    return STFooterHeight(t, [self tableView:t titleForFooterInSection:s]);
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    NSArray *a = [STAccounts all];
    if ((NSUInteger)ip.row == a.count)
        return STCell(t, STText(@"Add Steam account", @"Přidat Steam účet"),
                      STText(@"Sign in with Steam Guard QR", @"Přihlášení přes QR ve Steam Guardu"));
    NSDictionary *account = a[(NSUInteger)ip.row];
    UITableViewCell *c = STCell(t, account[@"name"], account[@"steamid"]);
    c.accessoryType = [[STAccounts active][@"steamid"] isEqualToString:account[@"steamid"]]
                          ? UITableViewCellAccessoryCheckmark
                          : UITableViewCellAccessoryNone;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    NSArray *a = [STAccounts all];
    if ((NSUInteger)ip.row < a.count)
    {
        [STAccounts select:STNDict(a[(NSUInteger)ip.row])[@"steamid"]];
        [t reloadData];
        return;
    }
    UINavigationController *nav =
        [[UINavigationController alloc] initWithRootViewController:[STLoginController new]];
    [[ALTheme shared] applyToNavigationBar:nav.navigationBar];
    [self presentViewController:nav animated:YES completion:nil];
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip
{
    return (NSUInteger)ip.row < [STAccounts all].count;
}
- (void)tableView:(UITableView *)t
    commitEditingStyle:(UITableViewCellEditingStyle)s
     forRowAtIndexPath:(NSIndexPath *)ip
{
    if (s == UITableViewCellEditingStyleDelete)
    {
        [STAccounts remove:STNDict([STAccounts all][(NSUInteger)ip.row])[@"steamid"]];
        [t reloadData];
    }
}
@end

@interface STSettingsController ()
@property(nonatomic) unsigned long long cacheBytes;
@end
@implementation STSettingsController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Settings", @"Nastavení");
}
- (void)viewWillAppear:(BOOL)a
{
    [super viewWillAppear:a];
    STThemeTable(self);
    [self.tableView reloadData];
    __weak STSettingsController *weak = self;
    [STData cacheUsage:^(unsigned long long bytes) {
        weak.cacheBytes = bytes;
        [weak.tableView reloadData];
    }];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s
{
    return 10;
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s
{
    return [NSString
        stringWithFormat:
            STText(@"Steamie %@ · Unofficial Steam client.\nPurchases finish on the official Steam website. "
                   @"Sale alerts are checked while opening/using Steamie; no helper server is used.",
                   @"Steamie %@ · Neoficiální Steam klient.\nNákupy dokončíš na oficiálním Steamu. Slevy se "
                   @"kontrolují při otevření/používání aplikace, bez pomocného serveru."),
            [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @""];
}
- (UIView *)tableView:(UITableView *)t viewForFooterInSection:(NSInteger)s
{
    return STFooter(t, [self tableView:t titleForFooterInSection:s]);
}
- (CGFloat)tableView:(UITableView *)t heightForFooterInSection:(NSInteger)s
{
    return STFooterHeight(t, [self tableView:t titleForFooterInSection:s]);
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip
{
    NSArray *names = @[
        STText(@"Dark appearance", @"Tmavý vzhled"), STText(@"Steam accounts", @"Steam účty"),
        STText(@"Store country", @"Země obchodu"), STText(@"Data Saver", @"Úsporný režim"),
        STText(@"Load images automatically", @"Automaticky načítat obrázky"),
        STText(@"Wishlist sale alerts", @"Upozornění na slevy wishlistu"),
        STText(@"Check wishlist sales now", @"Zkontrolovat slevy nyní"),
        STText(@"Cache storage", @"Úložiště mezipaměti"), STText(@"Clear cache", @"Vymazat mezipaměť"),
        STText(@"Free device storage", @"Volné místo v zařízení")
    ];
    NSString *detail = @"";
    if (ip.row == 2)
        detail = STCountry();
    if (ip.row == 3)
        detail = STText(@"Smaller images and a lower trailer download limit",
                        @"Menší obrázky a nižší limit stahování trailerů");
    if (ip.row == 5)
        detail = STText(@"Checks when Steamie is opened", @"Kontrola při otevření Steamie");
    if (ip.row == 7)
        detail = [ALUtils formatFileSize:self.cacheBytes];
    if (ip.row == 8)
        detail = STText(@"Keeps logins, favorites, notes and collections",
                        @"Zachová přihlášení, oblíbené hry, poznámky a kolekce");
    if (ip.row == 9)
    {
        NSDictionary *a = [[NSFileManager defaultManager] attributesOfFileSystemForPath:NSHomeDirectory()
                                                                                  error:NULL];
        detail = [ALUtils formatFileSize:[a[NSFileSystemFreeSize] unsignedLongLongValue]];
    }
    UITableViewCell *c = STCell(t, names[(NSUInteger)ip.row], detail);
    if (ip.row == 0 || ip.row == 3 || ip.row == 4 || ip.row == 5)
    {
        UISwitch *sw = [UISwitch new];
        sw.tag = ip.row;
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        sw.on = ip.row == 0   ? [ALTheme shared].isDark
                : ip.row == 3 ? [d boolForKey:@"SteamLowData"]
                : ip.row == 4 ? ![d objectForKey:@"SteamLoadImages"] || [d boolForKey:@"SteamLoadImages"]
                              : [d boolForKey:@"SteamSaleAlerts"];
        [sw addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
        c.accessoryView = sw;
        c.accessoryType = UITableViewCellAccessoryNone;
    }
    if (ip.row == 7 || ip.row == 9)
        c.accessoryType = UITableViewCellAccessoryNone;
    return c;
}
- (void)toggle:(UISwitch *)sw
{
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (sw.tag == 0)
        [[ALTheme shared] setDark:sw.on];
    if (sw.tag == 3)
        [d setBool:sw.on forKey:@"SteamLowData"];
    if (sw.tag == 4)
        [d setBool:sw.on forKey:@"SteamLoadImages"];
    if (sw.tag == 5)
    {
        [d setBool:sw.on forKey:@"SteamSaleAlerts"];
        if (sw.on)
        {
            STRequestNotifications();
            [STServices checkSales];
        }
    }
    [d synchronize];
    STThemeTable(self);
    [self.tableView reloadData];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip
{
    [t deselectRowAtIndexPath:ip animated:YES];
    __weak STSettingsController *weak = self;
    if (ip.row == 1)
        STAccountsPush(self);
    if (ip.row == 2)
        STPrompt(self, STText(@"Store country code (CZ, US, GB…)", @"Kód země obchodu (CZ, US, GB…)"),
                 STCountry(), NO, ^(NSString *text) {
                     NSString *cc = [[text
                         stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                         uppercaseString];
                     if (![[NSLocale ISOCountryCodes] containsObject:cc])
                     {
                         STInfo(STText(@"Enter a valid two-letter country code.",
                                       @"Zadej platný dvoupísmenný kód země."));
                         return;
                     }
                     [[NSUserDefaults standardUserDefaults] setObject:cc forKey:@"SteamCountry"];
                     [weak.tableView reloadData];
                 });
    if (ip.row == 6)
    {
        if (![[NSUserDefaults standardUserDefaults] boolForKey:@"SteamSaleAlerts"])
            STInfo(STText(@"Enable sale alerts first.", @"Nejdřív zapni upozornění na slevy."));
        else
        {
            [STData setValue:@0 key:@"lastSaleCheck"];
            [STServices checkSales];
            STInfo(STText(@"Checking wishlist prices. New price changes will appear as notifications.",
                          @"Kontroluji ceny wishlistu. Nové změny cen se zobrazí jako upozornění."));
        }
    }
    if (ip.row == 8)
        STChoose(self, STText(@"Delete downloaded cache?", @"Vymazat staženou mezipaměť?"),
                 @[ STText(@"Clear cache", @"Vymazat mezipaměť") ], ^(NSInteger i) {
                     [STData clearCache];
                     weak.cacheBytes = 0;
                     [weak.tableView reloadData];
                 });
}
@end
