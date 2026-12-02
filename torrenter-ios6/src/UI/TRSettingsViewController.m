#import "TRSettingsViewController.h"
#import "TRTheme.h"
#import "TRCommon.h"
#import "TRSettings.h"
#import "TRBackgroundManager.h"

@implementation TRSettingsViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Settings");
    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TRThemeDidChangeNotification object:nil];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme
{
    TRTheme *th = [TRTheme shared];
    self.view.backgroundColor = [th tableBackgroundColor];
    self.tableView.backgroundColor = [th tableBackgroundColor];
    self.tableView.separatorColor = [th separatorColor];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 5;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == 0) return 1; // Appearance
    if (section == 1) return 2; // Network
    if (section == 2) return 2; // Background
    if (section == 3) return 2; // Seeding & Limits
    if (section == 4) return 1; // About
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (section == 0) return L(@"Appearance");
    if (section == 1) return L(@"Network & Data");
    if (section == 2) return L(@"Background & Power");
    if (section == 3) return L(@"Seeding");
    if (section == 4) return L(@"About Torrenter");
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (section == 2) return L(@"Background keepalive plays a silent audio stream to keep downloads running when the screen is locked.");
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellId = @"TRSettingsCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }

    cell.backgroundColor = [[TRTheme shared] cellBackgroundColor];
    cell.textLabel.textColor = [[TRTheme shared] primaryTextColor];
    cell.detailTextLabel.textColor = [[TRTheme shared] secondaryTextColor];
    cell.accessoryView = nil;

    TRSettings *settings = [TRSettings sharedSettings];

    if (indexPath.section == 0) {
        // Appearance
        cell.textLabel.text = L(@"Dark Mode");
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = settings.isDarkMode;
        [sw addTarget:self action:@selector(darkModeToggled:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    } else if (indexPath.section == 1) {
        // Network
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Wi-Fi Only");
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = settings.wifiOnly;
            [sw addTarget:self action:@selector(wifiOnlyToggled:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Listening Port");
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld", (long)settings.listenPort];
        }
    } else if (indexPath.section == 2) {
        // Background
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Audio Keepalive");
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = settings.backgroundAudioKeepalive;
            [sw addTarget:self action:@selector(keepaliveToggled:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Completion Notifications");
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = settings.localNotificationsEnabled;
            [sw addTarget:self action:@selector(notificationsToggled:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        }
    } else if (indexPath.section == 3) {
        // Seeding
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Stop When Seeded");
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = settings.stopWhenSeeded;
            [sw addTarget:self action:@selector(stopWhenSeededToggled:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Ratio Limit");
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%.1f", settings.seedRatioLimit];
        }
    } else if (indexPath.section == 4) {
        // About
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Version");
            cell.detailTextLabel.text = TRAppVersion();
        }
    }

    return cell;
}

- (void)darkModeToggled:(UISwitch *)sw
{
    [[TRTheme shared] setDark:sw.on];
}

- (void)wifiOnlyToggled:(UISwitch *)sw
{
    [TRSettings sharedSettings].wifiOnly = sw.on;
    [[TRSettings sharedSettings] save];
}

- (void)keepaliveToggled:(UISwitch *)sw
{
    [TRSettings sharedSettings].backgroundAudioKeepalive = sw.on;
    [[TRSettings sharedSettings] save];
    if (sw.on) {
        [[TRBackgroundManager sharedManager] startBackgroundKeepalive];
    } else {
        [[TRBackgroundManager sharedManager] stopBackgroundKeepalive];
    }
}

- (void)notificationsToggled:(UISwitch *)sw
{
    [TRSettings sharedSettings].localNotificationsEnabled = sw.on;
    [[TRSettings sharedSettings] save];
}

- (void)stopWhenSeededToggled:(UISwitch *)sw
{
    [TRSettings sharedSettings].stopWhenSeeded = sw.on;
    [[TRSettings sharedSettings] save];
}

@end
