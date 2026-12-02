#import "IMSettingsViewController.h"
#import "IMCommon.h"

@interface IMSettingsViewController () {
    UITableView *_tableView;
    UITextField *_hostField;
    UITextField *_portField;
    NSString *_protocol;
    NSInteger _sampleRate;
}
@end

@implementation IMSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = IMLocalizedString(@"SETTINGS");

    UIBarButtonItem *doneBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                             target:self
                                                                             action:@selector(doneTapped)];
    self.navigationItem.rightBarButtonItem = doneBtn;

    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    NSString *host = [defs stringForKey:IM_KEY_HOST];
    if (!host) host = IM_DEFAULT_HOST;
    NSInteger port = [defs integerForKey:IM_KEY_PORT];
    if (port == 0) port = IM_DEFAULT_PORT;
    _protocol = [defs stringForKey:IM_KEY_PROTOCOL];
    if (!_protocol) _protocol = IM_DEFAULT_PROTOCOL;
    _sampleRate = [defs integerForKey:IM_KEY_SAMPLE_RATE];
    if (_sampleRate == 0) _sampleRate = IM_DEFAULT_SAMPLE_RATE;

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];
}

- (void)doneTapped {
    [self.view endEditing:YES];

    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    NSString *h = _hostField.text;
    if (h.length > 0) [defs setObject:h forKey:IM_KEY_HOST];

    NSInteger p = [_portField.text integerValue];
    if (p > 0 && p < 65536) [defs setInteger:p forKey:IM_KEY_PORT];

    [defs setObject:_protocol forKey:IM_KEY_PROTOCOL];
    [defs setInteger:_sampleRate forKey:IM_KEY_SAMPLE_RATE];
    [defs synchronize];

    if ([self.delegate respondsToSelector:@selector(settingsDidUpdate)]) {
        [self.delegate settingsDidUpdate];
    }
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 2; // Host, Port
    if (section == 1) return 4; // Protocols (AndroidMic UDP, AndroidMic TCP, Raw UDP, Raw TCP)
    if (section == 2) return 3; // Sample Rate (16kHz, 44.1kHz, 48kHz)
    return 1; // About
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return IMLocalizedString(@"TARGET_HOST");
    if (section == 1) return IMLocalizedString(@"PROTOCOL");
    if (section == 2) return IMLocalizedString(@"SAMPLE_RATE");
    return IMLocalizedString(@"ABOUT_HEADER");
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 3) return 76.0;
    return 44.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSString *cellId = [NSString stringWithFormat:@"Cell_%ld_%ld", (long)indexPath.section, (long)indexPath.row];
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cellId];
    }

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"PC IP";
            if (!_hostField) {
                _hostField = [[UITextField alloc] initWithFrame:CGRectMake(80, 10, cell.contentView.bounds.size.width - 95, 26)];
                _hostField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                _hostField.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
                _hostField.returnKeyType = UIReturnKeyDone;
                _hostField.textAlignment = IM_ALIGN_RIGHT;
                _hostField.delegate = self;
                _hostField.text = [[NSUserDefaults standardUserDefaults] stringForKey:IM_KEY_HOST] ?: IM_DEFAULT_HOST;
            }
            [cell.contentView addSubview:_hostField];
        } else {
            cell.textLabel.text = @"Port (54345)";
            if (!_portField) {
                _portField = [[UITextField alloc] initWithFrame:CGRectMake(120, 10, cell.contentView.bounds.size.width - 135, 26)];
                _portField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                _portField.keyboardType = UIKeyboardTypeNumberPad;
                _portField.returnKeyType = UIReturnKeyDone;
                _portField.textAlignment = IM_ALIGN_RIGHT;
                _portField.delegate = self;
                NSInteger p = [[NSUserDefaults standardUserDefaults] integerForKey:IM_KEY_PORT];
                _portField.text = [NSString stringWithFormat:@"%ld", (long)(p > 0 ? p : IM_DEFAULT_PORT)];
            }
            [cell.contentView addSubview:_portField];
        }
    } else if (indexPath.section == 1) {
        NSArray *protos = @[@"AndroidMic UDP", @"AndroidMic TCP", @"UDP", @"TCP"];
        NSArray *titles = @[
            @"AndroidMic (UDP 54345)",
            @"AndroidMic (TCP 54345)",
            @"Raw PCM (UDP)",
            @"Raw PCM (TCP)"
        ];
        NSString *pVal = protos[indexPath.row];
        cell.textLabel.text = titles[indexPath.row];
        cell.accessoryType = [_protocol isEqualToString:pVal] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"16 000 Hz (AndroidMic Default)";
            cell.accessoryType = (_sampleRate == 16000) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"44 100 Hz (CD Quality)";
            cell.accessoryType = (_sampleRate == 44100) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        } else if (indexPath.row == 2) {
            cell.textLabel.text = @"48 000 Hz (Studio Quality)";
            cell.accessoryType = (_sampleRate == 48000) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        }
    } else {
        cell.textLabel.text = @"Streams live microphone audio directly to PC (AndroidMic desktop app on port 54345, Raw UDP/TCP, or live HTTP WAV on port 8080) without saving audio.";
        cell.textLabel.font = [UIFont systemFontOfSize:12.0];
        cell.textLabel.numberOfLines = 0;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1) {
        NSArray *protos = @[@"AndroidMic UDP", @"AndroidMic TCP", @"UDP", @"TCP"];
        _protocol = protos[indexPath.row];
        [_tableView reloadData];
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0) _sampleRate = 16000;
        else if (indexPath.row == 1) _sampleRate = 44100;
        else if (indexPath.row == 2) _sampleRate = 48000;
        [_tableView reloadData];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

@end
