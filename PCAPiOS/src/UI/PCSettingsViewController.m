#import "PCSettingsViewController.h"
#import "PCCommon.h"
#import "PCTheme.h"
#import "PCSettings.h"
#import "PCCaptureServer.h"
#import "PCCaptureStore.h"
#import "PCPCAPExporter.h"

@interface PCSettingsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@end

@implementation PCSettingsViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        self.title = L(@"settings_title");
        self.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"tab_settings")
                                                        image:[PCTheme tabIconSettings]
                                                          tag:3];
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [RetroUIKit groupedTableBackgroundColor];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.backgroundView = nil;
    _tableView.backgroundColor = [RetroUIKit groupedTableBackgroundColor];
    [self.view addSubview:_tableView];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [_tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 4;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    switch (section) {
        case 0: return L(@"settings_sec_capture");
        case 1: return L(@"settings_sec_endpoints");
        case 2: return L(@"settings_sec_export");
        case 3: return L(@"settings_sec_about");
        default: return nil;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (section == 0) {
        return L(@"settings_footer_capture");
    } else if (section == 1) {
        return L(@"settings_footer_proxy");
    }
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    switch (section) {
        case 0: return 5;
        case 1: return 3;
        case 2: return 6;
        case 3: return 2;
        default: return 0;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    PCSettings *s = [PCSettings sharedSettings];

    if (indexPath.section == 0) {
        static NSString * const kSwitchCell = @"PCSwitchCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kSwitchCell];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:kSwitchCell];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.font = [UIFont boldSystemFontOfSize:13.5f];
        }
        UIControl *sw = [RetroUIKit createSwitch];
        sw.tag = 100 + indexPath.row;
        [sw addTarget:self action:@selector(switchToggled:) forControlEvents:UIControlEventValueChanged];

        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"setting_hook_enabled");
            [RetroUIKit setSwitch:sw on:s.hookEnabled animated:NO];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"setting_proxy_enabled");
            [RetroUIKit setSwitch:sw on:s.proxyEnabled animated:NO];
        } else if (indexPath.row == 2) {
            cell.textLabel.text = L(@"setting_bg_keepalive");
            [RetroUIKit setSwitch:sw on:s.backgroundKeepAlive animated:NO];
        } else if (indexPath.row == 3) {
            cell.textLabel.text = L(@"setting_capture_bodies");
            [RetroUIKit setSwitch:sw on:s.captureBodies animated:NO];
        } else if (indexPath.row == 4) {
            cell.textLabel.text = L(@"setting_verify_tls");
            [RetroUIKit setSwitch:sw on:s.verifyTLS animated:NO];
        }
        cell.accessoryView = sw;
        return cell;
    }

    if (indexPath.section == 1) {
        static NSString * const kInfoCell = @"PCInfoCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kInfoCell];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:kInfoCell];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:13.0f];
            cell.detailTextLabel.font = [UIFont fontWithName:@"Courier" size:12.0f] ?: [UIFont systemFontOfSize:12.0f];
        }
        NSInteger port = [PCCaptureServer sharedServer].activeProxyPort;
        if (port <= 0) port = 8888;
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"setting_proxy_port");
            cell.detailTextLabel.text = [NSString stringWithFormat:@"127.0.0.1:%ld", (long)port];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"setting_lan_proxy");
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@:%ld", PCDeviceLANAddress(), (long)port];
        } else {
            cell.textLabel.text = L(@"setting_spool_file");
            cell.detailTextLabel.text = PCSpoolEventsFilePath();
        }
        return cell;
    }

    if (indexPath.section == 2) {
        static NSString * const kExpCell = @"PCExportCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kExpCell];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:kExpCell];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0f];
            cell.textLabel.textAlignment = PCTextAlignmentCenter();
        }
        cell.textLabel.textColor = [PCTheme primaryBlue];
        switch (indexPath.row) {
            case 0: cell.textLabel.text = L(@"setting_export_pcap"); break;
            case 1: cell.textLabel.text = L(@"setting_export_har"); break;
            case 2: cell.textLabel.text = L(@"setting_export_json"); break;
            case 3: cell.textLabel.text = L(@"setting_export_curl"); break;
            case 4: cell.textLabel.text = L(@"btn_load_sample"); break;
            case 5:
                cell.textLabel.text = L(@"setting_clear_all");
                cell.textLabel.textColor = [UIColor colorWithRed:0.78f green:0.16f blue:0.18f alpha:1.0f];
                break;
        }
        return cell;
    }

    static NSString * const kAboutCell = @"PCAboutCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kAboutCell];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:kAboutCell];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    if (indexPath.row == 0) {
        cell.textLabel.text = [NSString stringWithFormat:@"PCAPiOS v%@", PCVersion];
        cell.detailTextLabel.text = @"HTTP/HTTPS Request, Argument & TLS Inspector (iOS 5–10 & arm64)";
    } else {
        cell.textLabel.text = @"Embedded TLS Engine";
        cell.detailTextLabel.text = @"mbedTLS 3.6.7 (TLS 1.2 + ECDHE + SNI)";
    }
    return cell;
}

- (void)switchToggled:(UIControl *)sender
{
    PCSettings *s = [PCSettings sharedSettings];
    BOOL on = [RetroUIKit isSwitchOn:sender];
    NSInteger idx = sender.tag - 100;

    if (idx == 0) s.hookEnabled = on;
    else if (idx == 1) s.proxyEnabled = on;
    else if (idx == 2) s.backgroundKeepAlive = on;
    else if (idx == 3) s.captureBodies = on;
    else if (idx == 4) s.verifyTLS = on;

    [s save];
    [[PCCaptureServer sharedServer] syncWithSettings];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section == 1) {
        UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
        NSString *val = cell.detailTextLabel.text;
        if ([val length] > 0) {
            [[UIPasteboard generalPasteboard] setString:val];
            [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
        }
        return;
    }

    if (indexPath.section == 2) {
        NSArray *records = [[PCCaptureStore sharedStore] allRecords];
        NSError *err = nil;

        if (indexPath.row == 0) {
            NSData *pcap = [PCPCAPExporter pcapDataForRecords:records];
            NSString *path = [PCPCAPExporter writeExportData:pcap extension:@"pcap" error:&err];
            if (path) {
                [[UIPasteboard generalPasteboard] setString:path];
                [RetroUIKit showAlertWithTitle:L(@"export_done_title")
                                       message:[NSString stringWithFormat:@"%lu reqs (%@)\n%@",
                                                (unsigned long)[records count],
                                                PCFormatBytes([pcap length]),
                                                path]];
            }
        } else if (indexPath.row == 1) {
            NSData *har = [PCPCAPExporter harDataForRecords:records];
            NSString *path = [PCPCAPExporter writeExportData:har extension:@"har" error:&err];
            if (path) {
                [[UIPasteboard generalPasteboard] setString:path];
                [RetroUIKit showAlertWithTitle:L(@"export_done_title")
                                       message:[NSString stringWithFormat:@"%lu reqs (%@)\n%@",
                                                (unsigned long)[records count],
                                                PCFormatBytes([har length]),
                                                path]];
            }
        } else if (indexPath.row == 2) {
            NSData *json = [PCPCAPExporter jsonDataForRecords:records];
            NSString *path = [PCPCAPExporter writeExportData:json extension:@"json" error:&err];
            if (path) {
                NSString *jsonStr = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
                if ([jsonStr length] > 0) {
                    [[UIPasteboard generalPasteboard] setString:jsonStr];
                }
                [RetroUIKit showAlertWithTitle:L(@"export_done_title")
                                       message:path];
            }
        } else if (indexPath.row == 3) {
            NSString *script = [PCPCAPExporter curlScriptForRecords:records];
            [[UIPasteboard generalPasteboard] setString:script];
            [RetroUIKit showAlertWithTitle:L(@"app_title")
                                   message:L(@"copied_alert")];
        } else if (indexPath.row == 4) {
            [[PCCaptureStore sharedStore] loadSampleTraffic];
            [RetroUIKit showAlertWithTitle:L(@"app_title")
                                   message:L(@"sample_loaded_msg")];
        } else if (indexPath.row == 5) {
            [[PCCaptureStore sharedStore] clearAll];
            [RetroUIKit showAlertWithTitle:L(@"app_title")
                                   message:L(@"cleared_msg")];
        }
    }
}

@end
