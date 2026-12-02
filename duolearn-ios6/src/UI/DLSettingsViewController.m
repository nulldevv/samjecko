#import "DLSettingsViewController.h"
#import "DLUserProgress.h"
#import "DLLocalization.h"
#import "DLLandingViewController.h"
#import "DLIcons.h"

@interface DLSettingsViewController ()

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISwitch *soundSwitch;
@property (nonatomic, strong) UITextField *serverField;

@end

@implementation DLSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = DLLocalized(@"tab_settings");
    [DLIcons styleAquaNavigationBar:self.navigationController.navigationBar];
    self.view.backgroundColor = [DLIcons aquaPinstripeBackgroundColor];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundView = nil;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.view addSubview:self.tableView];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.title = DLLocalized(@"tab_settings");
    [self.tableView reloadData];
}

#pragma mark - Table View

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return DLLocalized(@"nav_language");
    if (section == 1) return DLLocalized(@"settings_sound");
    return @"LingoLearn";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 1;
    if (section == 1) return 2;
    return 2;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = nil;
    DLUserProgress *prog = [DLUserProgress sharedProgress];

    if (indexPath.section == 0) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
        cell.textLabel.text = DLLocalized(@"settings_change_course");
        cell.imageView.image = [DLIcons flagIconForCourseId:prog.activeCourseId ?: @"cs_en" size:CGSizeMake(26, 18)];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ -> %@", [prog.activeFromLanguage uppercaseString], [prog.activeLearningLanguage uppercaseString]];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            cell.textLabel.text = DLLocalized(@"settings_sound");
            cell.selectionStyle = UITableViewCellSelectionStyleNone;

            self.soundSwitch = [[UISwitch alloc] init];
            self.soundSwitch.on = prog.soundEnabled;
            [self.soundSwitch addTarget:self action:@selector(soundSwitched:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = self.soundSwitch;
        } else {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;

            self.serverField = [[UITextField alloc] initWithFrame:CGRectMake(20, 10, self.view.bounds.size.width - 40, 26)];
            self.serverField.placeholder = @"https://www.duolingo.com";
            self.serverField.text = prog.customServerURL;
            self.serverField.font = [UIFont systemFontOfSize:14.0];
            self.serverField.delegate = self;
            self.serverField.returnKeyType = UIReturnKeyDone;
            self.serverField.clearButtonMode = UITextFieldViewModeWhileEditing;
            [cell.contentView addSubview:self.serverField];
        }
    } else {
        if (indexPath.row == 0) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            cell.textLabel.text = DLLocalized(@"settings_reset");
            cell.textLabel.textColor = [UIColor colorWithRed:0.80 green:0.12 blue:0.15 alpha:1.0];
            cell.textLabel.textAlignment = (NSTextAlignment)1;
        } else {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
            cell.textLabel.text = @"Version";
            cell.detailTextLabel.text = @"1.2.0 (iOS 5–10 Aqua)";
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section == 0) {
        DLLandingViewController *landing = [[DLLandingViewController alloc] init];
        landing.isModalPicker = YES;
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:landing];
        [DLIcons styleAquaNavigationBar:nav.navigationBar];
        [self presentViewController:nav animated:YES completion:nil];
    } else if (indexPath.section == 2 && indexPath.row == 0) {
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:DLLocalized(@"settings_reset")
                                                     message:@""
                                                    delegate:self
                                           cancelButtonTitle:DLLocalized(@"cancel")
                                           otherButtonTitles:@"OK", nil];
        [av show];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == 1) {
        [[DLUserProgress sharedProgress] resetProgress];
        [self.tableView reloadData];
    }
}

- (void)soundSwitched:(UISwitch *)sender {
    [DLUserProgress sharedProgress].soundEnabled = sender.isOn;
    [[DLUserProgress sharedProgress] save];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    [DLUserProgress sharedProgress].customServerURL = textField.text;
    [[DLUserProgress sharedProgress] save];
    return YES;
}

@end
