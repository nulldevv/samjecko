// WPSettingsViewController.m - Connection settings and preferences.
#import "WPSettingsViewController.h"
#import "WPClient.h"
#import "WPDiscovery.h"
#import "WPTheme.h"
#import "WPCommon.h"

@interface WPSettingsViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate> {
    UITableView *_tableView;
    UITextField *_hostField;
    UITextField *_portField;
}
@end

@implementation WPSettingsViewController

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.title = L(@"Settings");
    self.view.backgroundColor = [WPTheme charcoalColor];

    if (self.navigationController.viewControllers[0] == self) {
        UIBarButtonItem *doneItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Done")
                                                                     style:UIBarButtonItemStyleDone
                                                                    target:self
                                                                    action:@selector(handleDone)];
        self.navigationItem.rightBarButtonItem = doneItem;
    }

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor clearColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleStateUpdate)
                                                 name:WPConnectionStateDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleDiscoveryUpdate)
                                                 name:WPDiscoveredServersDidChangeNotification
                                               object:nil];

    [[WPDiscovery sharedDiscovery] startDiscovery];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];
    [self saveTextFields];
}

- (void)handleDone
{
    [self saveTextFields];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)handleStateUpdate
{
    [_tableView reloadData];
}

- (void)handleDiscoveryUpdate
{
    [_tableView reloadData];
}

- (void)saveTextFields
{
    if (_hostField.text && [_hostField.text length] > 0) {
        [[NSUserDefaults standardUserDefaults] setObject:_hostField.text forKey:@"WPPreferredHost"];
    }
    if (_portField.text && [_portField.text length] > 0) {
        [[NSUserDefaults standardUserDefaults] setInteger:[_portField.text integerValue] forKey:@"WPPreferredPort"];
    }
    [[NSUserDefaults standardUserDefaults] synchronize];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 4; // 0: Connection, 1: Discovered, 2: Preferences, 3: About
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    switch (section) {
        case 0: return L(@"Connection");
        case 1: return L(@"Discovered Servers");
        case 2: return L(@"Preferences");
        case 3: return L(@"About");
        default: return nil;
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    switch (section) {
        case 0: return 3; // Host, Port, Connect/Disconnect button
        case 1: {
            NSInteger count = [[WPDiscovery sharedDiscovery].discoveredServers count];
            return count > 0 ? count : 1;
        }
        case 2: return 3; // Vibrate, Keep awake, Artwork layout
        case 3: return 2; // Version, MusicBee Remote
        default: return 0;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            static NSString *CellId = @"HostCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
                cell.backgroundColor = [WPTheme cardBackgroundColor];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;

                UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(16, 12, 110, 22)];
                lbl.text = L(@"Server IP Address");
                lbl.font = [UIFont boldSystemFontOfSize:14.0];
                lbl.textColor = [WPTheme textSecondaryColor];
                lbl.backgroundColor = [UIColor clearColor];
                [cell.contentView addSubview:lbl];

                _hostField = [[UITextField alloc] initWithFrame:CGRectMake(130, 10, cell.contentView.bounds.size.width - 145, 26)];
                _hostField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                _hostField.font = [UIFont systemFontOfSize:15.0];
                _hostField.textColor = [WPTheme textPrimaryColor];
                _hostField.placeholder = @"192.168.1.100";
                _hostField.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
                _hostField.autocorrectionType = UITextAutocorrectionTypeNo;
                _hostField.autocapitalizationType = UITextAutocapitalizationTypeNone;
                _hostField.returnKeyType = UIReturnKeyDone;
                _hostField.delegate = self;

                NSString *savedHost = [[NSUserDefaults standardUserDefaults] stringForKey:@"WPPreferredHost"];
                _hostField.text = savedHost ?: @"";
                [cell.contentView addSubview:_hostField];
            }
            return cell;
        } else if (indexPath.row == 1) {
            static NSString *CellId = @"PortCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
                cell.backgroundColor = [WPTheme cardBackgroundColor];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;

                UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(16, 12, 110, 22)];
                lbl.text = L(@"Port");
                lbl.font = [UIFont boldSystemFontOfSize:14.0];
                lbl.textColor = [WPTheme textSecondaryColor];
                lbl.backgroundColor = [UIColor clearColor];
                [cell.contentView addSubview:lbl];

                _portField = [[UITextField alloc] initWithFrame:CGRectMake(130, 10, cell.contentView.bounds.size.width - 145, 26)];
                _portField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                _portField.font = [UIFont systemFontOfSize:15.0];
                _portField.textColor = [WPTheme textPrimaryColor];
                _portField.placeholder = @"3000";
                _portField.keyboardType = UIKeyboardTypeNumberPad;
                _portField.returnKeyType = UIReturnKeyDone;
                _portField.delegate = self;

                NSInteger savedPort = [[NSUserDefaults standardUserDefaults] integerForKey:@"WPPreferredPort"];
                _portField.text = savedPort > 0 ? [NSString stringWithFormat:@"%ld", (long)savedPort] : @"3000";
                [cell.contentView addSubview:_portField];
            }
            return cell;
        } else {
            static NSString *CellId = @"ButtonCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
                cell.backgroundColor = [WPTheme cardBackgroundColor];
                cell.textLabel.textAlignment = UITextAlignmentCenter;
                cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
            }

            BOOL connected = ([WPClient sharedClient].connectionState == WPConnectionStateConnected);
            BOOL connecting = ([WPClient sharedClient].connectionState == WPConnectionStateConnecting ||
                               [WPClient sharedClient].connectionState == WPConnectionStateHandshaking);

            if (connected) {
                cell.textLabel.text = L(@"Disconnect");
                cell.textLabel.textColor = [UIColor colorWithRed:0.95 green:0.25 blue:0.2 alpha:1.0];
            } else if (connecting) {
                cell.textLabel.text = L(@"Connecting...");
                cell.textLabel.textColor = [WPTheme amberColor];
            } else {
                cell.textLabel.text = L(@"Connect");
                cell.textLabel.textColor = [WPTheme amberColor];
            }
            return cell;
        }
    } else if (indexPath.section == 1) {
        NSArray *servers = [WPDiscovery sharedDiscovery].discoveredServers;
        if ([servers count] == 0) {
            static NSString *CellId = @"NoServersCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
                cell.backgroundColor = [WPTheme cardBackgroundColor];
                cell.textLabel.textColor = [WPTheme textSecondaryColor];
                cell.textLabel.font = [UIFont italicSystemFontOfSize:14.0];
                cell.detailTextLabel.textColor = [WPTheme textSecondaryColor];
                cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
            }
            cell.textLabel.text = L(@"Searching for MusicBee...");
            cell.detailTextLabel.text = L(@"No servers found yet");
            return cell;
        }

        static NSString *CellId = @"ServerCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
            cell.backgroundColor = [WPTheme cardBackgroundColor];
            cell.textLabel.textColor = [WPTheme textPrimaryColor];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
            cell.detailTextLabel.textColor = [WPTheme amberLightColor];
            cell.detailTextLabel.font = [UIFont systemFontOfSize:13.0];
        }

        WPServerInfo *server = servers[indexPath.row];
        cell.textLabel.text = server.name;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@:%ld", server.host, (long)server.port];

        BOOL isCurrent = [[WPClient sharedClient].currentServer isEqual:server] &&
                         ([WPClient sharedClient].connectionState == WPConnectionStateConnected);
        cell.accessoryType = isCurrent ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;

        return cell;
    } else if (indexPath.section == 2) {
        static NSString *CellId = @"SwitchCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
            cell.backgroundColor = [WPTheme cardBackgroundColor];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
            cell.textLabel.textColor = [WPTheme textPrimaryColor];
        }

        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Vibrate on Track Change");
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = [WPClient sharedClient].vibrateOnTrackChange;
            [sw addTarget:self action:@selector(handleVibrateChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Keep Screen Awake");
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = [WPClient sharedClient].keepScreenAwake;
            [sw addTarget:self action:@selector(handleScreenChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else {
            cell.textLabel.text = L(@"Cover on the Left");
            UISwitch *sw = [[UISwitch alloc] init];
            sw.accessibilityLabel = cell.textLabel.text;
            sw.on = [[NSUserDefaults standardUserDefaults] boolForKey:WPSideBySideArtworkPreference];
            [sw addTarget:self action:@selector(handleArtworkLayoutChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        }
        return cell;
    } else {
        static NSString *CellId = @"AboutCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
            cell.backgroundColor = [WPTheme cardBackgroundColor];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
            cell.textLabel.textColor = [WPTheme textPrimaryColor];
            cell.detailTextLabel.font = [UIFont systemFontOfSize:14.0];
            cell.detailTextLabel.textColor = [WPTheme textSecondaryColor];
        }

        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Version");
            cell.detailTextLabel.text = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
        } else {
            cell.textLabel.text = L(@"MusicBee Remote Client");
            cell.detailTextLabel.text = @"iOS 6";
        }
        return cell;
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [self.view endEditing:YES];

    if (indexPath.section == 0 && indexPath.row == 2) {
        BOOL connected = ([WPClient sharedClient].connectionState == WPConnectionStateConnected);
        if (connected) {
            [[WPClient sharedClient] disconnect];
        } else {
            [self saveTextFields];
            NSString *host = _hostField.text;
            NSInteger port = [_portField.text integerValue];
            if (!host || [host length] == 0) {
                host = @"192.168.1.100";
            }
            if (port <= 0) port = 3000;
            [[WPClient sharedClient] connectToHost:host port:port];
        }
    } else if (indexPath.section == 1) {
        NSArray *servers = [WPDiscovery sharedDiscovery].discoveredServers;
        if (indexPath.row < (NSInteger)[servers count]) {
            WPServerInfo *server = servers[indexPath.row];
            _hostField.text = server.host;
            _portField.text = [NSString stringWithFormat:@"%ld", (long)server.port];
            [self saveTextFields];
            [[WPClient sharedClient] connectToServer:server];
        }
    }
}

- (void)handleVibrateChanged:(UISwitch *)sw
{
    [WPClient sharedClient].vibrateOnTrackChange = sw.on;
}

- (void)handleScreenChanged:(UISwitch *)sw
{
    [WPClient sharedClient].keepScreenAwake = sw.on;
}

- (void)handleArtworkLayoutChanged:(UISwitch *)sw
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:sw.on forKey:WPSideBySideArtworkPreference];
    [defaults synchronize];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [textField resignFirstResponder];
    return YES;
}

@end
