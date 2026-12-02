#import "TTAboutViewController.h"
#import "TNCommon.h"
#import "TNUtils.h"

@interface TTAboutViewController () <UIAlertViewDelegate>
@end

@implementation TTAboutViewController

- (instancetype)init
{
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) self.title = L(@"About");
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == 0) return 2;
    if (section == 1) return 2;
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (section == 0) return @"TimeTable";
    if (section == 1) return L(@"Data & Services");
    if (section == 2) return @"Yandex.Raspisaniya (РЖД / Электрички)";
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (section == 2) {
        return @"Supports worldwide transit via Transitous/MOTIS and Russian commuter/suburban trains (электрички, МЦД, Сапсан, Ласточка, РЖД) via Yandex.Raspisaniya API (yandex.ru/dev/rasp/raspapi).";
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellID = @"AboutCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cellID];
    }
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.textLabel.textColor = [UIColor blackColor];
    cell.detailTextLabel.text = nil;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Version");
            cell.detailTextLabel.text = [TNUtils appVersion];
        } else {
            cell.textLabel.text = L(@"Platform");
            cell.detailTextLabel.text = @"iOS 6 (armv7)";
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Timetables & Delays");
            cell.detailTextLabel.text = @"Transitous / MOTIS";
        } else {
            cell.textLabel.text = @"Russian Railways (РЖД)";
            cell.detailTextLabel.text = @"Yandex.Raspisaniya";
        }
    } else {
        NSString *key = [[NSUserDefaults standardUserDefaults] stringForKey:@"TT_YandexRaspApiKey"];
        cell.textLabel.text = @"Yandex Rasp API Key";
        cell.detailTextLabel.text = key.length > 0 ? @"Configured" : @"Built-in + Optional Key";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 2 && indexPath.row == 0) {
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:@"Yandex.Raspisaniya API"
                                                     message:@"Optional API key from yandex.ru/dev/rasp/raspapi/ for live api.rasp.yandex.net/v3.0/ queries:"
                                                    delegate:self
                                           cancelButtonTitle:L(@"Cancel")
                                           otherButtonTitles:@"Save", nil];
        av.alertViewStyle = UIAlertViewStylePlainTextInput;
        UITextField *tf = [av textFieldAtIndex:0];
        tf.placeholder = @"API Key (optional)";
        tf.text = [[NSUserDefaults standardUserDefaults] stringForKey:@"TT_YandexRaspApiKey"] ?: @"";
        [av show];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == alertView.cancelButtonIndex) return;
    NSString *key = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [[NSUserDefaults standardUserDefaults] setObject:key ?: @"" forKey:@"TT_YandexRaspApiKey"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self.tableView reloadData];
}

@end
