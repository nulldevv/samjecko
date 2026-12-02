#import "TVSettingsViewController.h"
#import "TVClient.h"
#import "TVCommon.h"

@interface TVSettingsViewController () <TVClientDelegate, UITextFieldDelegate> {
    UITableView *_tableView;
    UITextField *_hostField;
    UITextField *_portField;
    NSString *_protocol;
    NSArray *_discovered;
    BOOL _isScanning;
    NSString *_pingStatus;
}
@end

@implementation TVSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = TVLocalizedString(@"SETTINGS");
    
    UIBarButtonItem *doneBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                             target:self
                                                                             action:@selector(doneTapped)];
    self.navigationItem.rightBarButtonItem = doneBtn;
    
    UIBarButtonItem *scanBtn = [[UIBarButtonItem alloc] initWithTitle:TVLocalizedString(@"SCAN")
                                                                style:UIBarButtonItemStyleBordered
                                                               target:self
                                                               action:@selector(scanTapped)];
    self.navigationItem.leftBarButtonItem = scanBtn;
    
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    _protocol = [defs stringForKey:TV_PREF_PROTO] ?: TV_DEFAULT_PROTO;
    _pingStatus = @"Checking...";
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];
    
    [TVClient sharedClient].delegate = self;
    _discovered = [[TVClient sharedClient].discoveredDevices copy];
    
    [self checkPing];
    [self scanTapped];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [[TVClient sharedClient] stopDiscovery];
}

- (void)scanTapped {
    _isScanning = YES;
    [[TVClient sharedClient] startDiscovery];
    [_tableView reloadData];
    
    // Stop auto after 6s
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        _isScanning = NO;
        [[TVClient sharedClient] stopDiscovery];
        [_tableView reloadData];
    });
}

- (void)tvClientDiscoveredDevicesUpdated:(NSArray *)devices {
    _discovered = [devices copy];
    [_tableView reloadData];
}

- (void)checkPing {
    [[TVClient sharedClient] pingActiveHostWithCompletion:^(BOOL isOnline) {
        _pingStatus = isOnline ? @"Online (Responding to Ping)" : @"Offline (Check WiFi / IP)";
        [_tableView reloadData];
    }];
}

- (void)doneTapped {
    [self.view endEditing:YES];
    
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    NSString *h = _hostField.text;
    if (h.length > 0) [defs setObject:h forKey:TV_PREF_HOST];
    
    NSInteger p = [_portField.text integerValue];
    if (p > 0 && p < 65536) [defs setInteger:p forKey:TV_PREF_PORT];
    
    [defs setObject:_protocol forKey:TV_PREF_PROTO];
    [defs synchronize];
    
    [TVClient sharedClient].host = h;
    [TVClient sharedClient].port = p;
    [TVClient sharedClient].protocol = _protocol;
    
    if ([self.delegate respondsToSelector:@selector(tvSettingsDidUpdate)]) {
        [self.delegate tvSettingsDidUpdate];
    }
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return _discovered.count > 0 ? _discovered.count : 1; // Discovered
    if (section == 1) return 2; // IP, Port
    if (section == 2) return 4; // Apple TV, Roku, Android, HTTP
    return 2; // Status ping, Info
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return _isScanning ? TVLocalizedString(@"SEC_DISCOVERED_SCANNING") : TVLocalizedString(@"SEC_DISCOVERED");
    if (section == 1) return TVLocalizedString(@"SEC_MANUAL");
    if (section == 2) return TVLocalizedString(@"SEC_PROTOCOL");
    return TVLocalizedString(@"SEC_STATUS");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSString *cellId = [NSString stringWithFormat:@"TVCell_%ld_%ld", (long)indexPath.section, (long)indexPath.row];
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellId];
    }
    
    if (indexPath.section == 0) {
        if (_discovered.count == 0) {
            cell.textLabel.text = _isScanning ? TVLocalizedString(@"SCANNING_WIFI") : TVLocalizedString(@"NO_DEVICES");
            cell.detailTextLabel.text = nil;
            cell.accessoryType = UITableViewCellAccessoryNone;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else {
            TVDiscoveredDevice *d = _discovered[indexPath.row];
            cell.textLabel.text = d.name;
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@:%ld", d.protocol, d.host, (long)d.port];
            BOOL isSel = [d.host isEqualToString:[TVClient sharedClient].host];
            cell.accessoryType = isSel ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
            cell.selectionStyle = UITableViewCellSelectionStyleBlue;
        }
    } else if (indexPath.section == 1) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        if (indexPath.row == 0) {
            cell.textLabel.text = TVLocalizedString(@"TV_HOST");
            if (!_hostField) {
                _hostField = [[UITextField alloc] initWithFrame:CGRectMake(110, 10, cell.contentView.bounds.size.width - 125, 26)];
                _hostField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                _hostField.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
                _hostField.returnKeyType = UIReturnKeyDone;
                _hostField.textAlignment = (NSTextAlignment)2;
                _hostField.delegate = self;
                _hostField.text = [[NSUserDefaults standardUserDefaults] stringForKey:TV_PREF_HOST] ?: TV_DEFAULT_HOST;
            }
            [cell.contentView addSubview:_hostField];
        } else {
            cell.textLabel.text = TVLocalizedString(@"TV_PORT");
            if (!_portField) {
                _portField = [[UITextField alloc] initWithFrame:CGRectMake(110, 10, cell.contentView.bounds.size.width - 125, 26)];
                _portField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                _portField.keyboardType = UIKeyboardTypeNumberPad;
                _portField.returnKeyType = UIReturnKeyDone;
                _portField.textAlignment = (NSTextAlignment)2;
                _portField.delegate = self;
                NSInteger p = [[NSUserDefaults standardUserDefaults] integerForKey:TV_PREF_PORT];
                _portField.text = [NSString stringWithFormat:@"%ld", (long)(p > 0 ? p : TV_DEFAULT_PORT)];
            }
            [cell.contentView addSubview:_portField];
        }
    } else if (indexPath.section == 2) {
        NSArray *protos = @[@"AppleTV", @"Roku", @"Android", @"HTTP"];
        NSArray *subtitles = @[@"AirPlay / DACP control (port 7000/3689)", @"Roku External Control (port 8060)", @"ADB keyevent TCP (port 5555)", @"REST API bridge (port 8080)"];
        cell.textLabel.text = protos[indexPath.row];
        cell.detailTextLabel.text = subtitles[indexPath.row];
        cell.accessoryType = [_protocol isEqualToString:protos[indexPath.row]] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
    } else {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Ping Reachability";
            cell.detailTextLabel.text = _pingStatus;
            cell.detailTextLabel.textColor = [_pingStatus hasPrefix:@"Online"] ? [UIColor colorWithRed:0.1 green:0.6 blue:0.1 alpha:1.0] : [UIColor redColor];
        } else {
            cell.textLabel.text = @"Target TV";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ (%@)", [TVClient sharedClient].deviceName ?: @"TV", [TVClient sharedClient].host];
        }
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && _discovered.count > 0) {
        TVDiscoveredDevice *d = _discovered[indexPath.row];
        [[TVClient sharedClient] selectDevice:d];
        _hostField.text = d.host;
        _portField.text = [NSString stringWithFormat:@"%ld", (long)d.port];
        _protocol = d.protocol;
        [self checkPing];
        [_tableView reloadData];
    } else if (indexPath.section == 2) {
        NSArray *protos = @[@"AppleTV", @"Roku", @"Android", @"HTTP"];
        _protocol = protos[indexPath.row];
        if ([_protocol isEqualToString:@"Android"]) {
            _portField.text = @"5555";
        } else if ([_protocol isEqualToString:@"Roku"]) {
            _portField.text = @"8060";
        } else if ([_protocol isEqualToString:@"AppleTV"]) {
            _portField.text = @"7000";
        }
        [_tableView reloadData];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

@end
