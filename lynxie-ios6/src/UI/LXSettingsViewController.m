#import "LXSettingsViewController.h"
#import "LXSettings.h"
#import "LXCommon.h"

@interface LXSettingsViewController () <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate> {
    UITableView *_tableView;
}
@end

@implementation LXSettingsViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"SETTINGS");

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"DONE")
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(dismissAction)];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];
}

- (void)dismissAction
{
    [[LXSettings sharedSettings] save];
    [self dismissViewControllerAnimated:YES completion:NULL];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 5;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    switch (section) {
        case 0: return L(@"DATA_SAVING");
        case 1: return L(@"APPEARANCE");
        case 2: return L(@"SEARCH_ENGINE");
        case 3: return L(@"USER_AGENT");
        case 4: return L(@"ABOUT");
        default: return nil;
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    switch (section) {
        case 0: return 3; // Images, Reader mode, Numbered links
        case 1: return 3; // Theme, Font size, Font family
        case 2: return 5; // DDG Lite, FrogFind, Wiby, Wikipedia, Google
        case 3: return 4; // Lynxie, Lynx, Safari, Chrome
        case 4: return 3; // Version, Engine, TLS
        default: return 0;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    LXSettings *s = [LXSettings sharedSettings];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            static NSString *CellId = @"LXImageCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
            }
            cell.textLabel.text = L(@"IMAGES_MODE");
            switch (s.imageMode) {
                case LXImageModeNone: cell.detailTextLabel.text = L(@"IMAGES_NONE"); break;
                case LXImageModeTapToLoad: cell.detailTextLabel.text = L(@"IMAGES_TAP"); break;
                case LXImageModeAlways: cell.detailTextLabel.text = L(@"IMAGES_ALWAYS"); break;
            }
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            return cell;
        } else if (indexPath.row == 1) {
            static NSString *CellId = @"LXReaderCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
                UISwitch *sw = [[UISwitch alloc] init];
                sw.tag = 101;
                [sw addTarget:self action:@selector(toggleReaderMode:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = sw;
            }
            cell.textLabel.text = L(@"READER_EXTRACTION");
            UISwitch *sw = (UISwitch *)cell.accessoryView;
            sw.on = s.readerMode;
            return cell;
        } else {
            static NSString *CellId = @"LXNumberedCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
            if (!cell) {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;
                UISwitch *sw = [[UISwitch alloc] init];
                sw.tag = 102;
                [sw addTarget:self action:@selector(toggleNumberedLinks:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = sw;
            }
            cell.textLabel.text = L(@"NUMBERED_LINKS");
            UISwitch *sw = (UISwitch *)cell.accessoryView;
            sw.on = s.numberedLinks;
            return cell;
        }
    } else if (indexPath.section == 1) {
        static NSString *CellId = @"LXAppearanceCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"THEME");
            switch (s.theme) {
                case LXThemePaper: cell.detailTextLabel.text = L(@"THEME_PAPER"); break;
                case LXThemeNight: cell.detailTextLabel.text = L(@"THEME_NIGHT"); break;
                case LXThemeGreen: cell.detailTextLabel.text = L(@"THEME_GREEN"); break;
                case LXThemeAmber: cell.detailTextLabel.text = L(@"THEME_AMBER"); break;
            }
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"FONT_SIZE");
            switch (s.fontSize) {
                case LXFontSizeSmall: cell.detailTextLabel.text = L(@"FONT_SMALL"); break;
                case LXFontSizeMedium: cell.detailTextLabel.text = L(@"FONT_MEDIUM"); break;
                case LXFontSizeLarge: cell.detailTextLabel.text = L(@"FONT_LARGE"); break;
                case LXFontSizeXLarge: cell.detailTextLabel.text = L(@"FONT_XLARGE"); break;
            }
        } else {
            cell.textLabel.text = L(@"FONT_FAMILY");
            switch (s.fontFamily) {
                case LXFontFamilySystem: cell.detailTextLabel.text = L(@"FONT_SYSTEM"); break;
                case LXFontFamilySerif: cell.detailTextLabel.text = L(@"FONT_SERIF"); break;
                case LXFontFamilyMono: cell.detailTextLabel.text = L(@"FONT_MONO"); break;
            }
        }
        return cell;
    } else if (indexPath.section == 2) {
        static NSString *CellId = @"LXSearchEngineCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
        }
        NSArray *engines = @[@"DuckDuckGo Lite", @"FrogFind", @"Wiby", @"Wikipedia Mobile", @"Google Lite"];
        cell.textLabel.text = engines[indexPath.row];
        cell.accessoryType = (s.searchEngine == indexPath.row) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        return cell;
    } else if (indexPath.section == 3) {
        static NSString *CellId = @"LXUserAgentCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
        }
        NSArray *uas = @[@"Lynxie (Mobile GSM)", @"Lynx (Terminal 2.9)", @"Mobile Safari 6.0", @"Mobile Chrome 125"];
        cell.textLabel.text = uas[indexPath.row];
        cell.accessoryType = (s.userAgent == indexPath.row) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        return cell;
    } else {
        static NSString *CellId = @"LXAboutCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"VERSION");
            cell.detailTextLabel.text = @"1.0.0 (iOS 5-10)";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"Engine";
            cell.detailTextLabel.text = @"Zero-JS Stream Parser";
        } else {
            cell.textLabel.text = @"Security";
            cell.detailTextLabel.text = @"TLS 1.2 / 1.3 (mbedTLS)";
        }
        return cell;
    }
}

- (void)toggleReaderMode:(UISwitch *)sw
{
    [LXSettings sharedSettings].readerMode = sw.on;
}

- (void)toggleNumberedLinks:(UISwitch *)sw
{
    [LXSettings sharedSettings].numberedLinks = sw.on;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    LXSettings *s = [LXSettings sharedSettings];

    if (indexPath.section == 0 && indexPath.row == 0) {
        // Image mode action sheet
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"IMAGES_MODE")
                                                           delegate:self
                                                  cancelButtonTitle:L(@"CANCEL")
                                             destructiveButtonTitle:nil
                                                  otherButtonTitles:L(@"IMAGES_NONE"), L(@"IMAGES_TAP"), L(@"IMAGES_ALWAYS"), nil];
        sheet.tag = 201;
        [sheet showInView:self.view];
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            // Theme action sheet
            UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"THEME")
                                                               delegate:self
                                                      cancelButtonTitle:L(@"CANCEL")
                                                 destructiveButtonTitle:nil
                                                      otherButtonTitles:L(@"THEME_PAPER"), L(@"THEME_NIGHT"), L(@"THEME_GREEN"), L(@"THEME_AMBER"), nil];
            sheet.tag = 202;
            [sheet showInView:self.view];
        } else if (indexPath.row == 1) {
            // Font size action sheet
            UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"FONT_SIZE")
                                                               delegate:self
                                                      cancelButtonTitle:L(@"CANCEL")
                                                 destructiveButtonTitle:nil
                                                      otherButtonTitles:L(@"FONT_SMALL"), L(@"FONT_MEDIUM"), L(@"FONT_LARGE"), L(@"FONT_XLARGE"), nil];
            sheet.tag = 203;
            [sheet showInView:self.view];
        } else if (indexPath.row == 2) {
            // Font family action sheet
            UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"FONT_FAMILY")
                                                               delegate:self
                                                      cancelButtonTitle:L(@"CANCEL")
                                                 destructiveButtonTitle:nil
                                                      otherButtonTitles:L(@"FONT_SYSTEM"), L(@"FONT_SERIF"), L(@"FONT_MONO"), nil];
            sheet.tag = 204;
            [sheet showInView:self.view];
        }
    } else if (indexPath.section == 2) {
        s.searchEngine = indexPath.row;
        [tableView reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
    } else if (indexPath.section == 3) {
        s.userAgent = indexPath.row;
        [tableView reloadSections:[NSIndexSet indexSetWithIndex:3] withRowAnimation:UITableViewRowAnimationNone];
    }
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    LXSettings *s = [LXSettings sharedSettings];

    if (actionSheet.tag == 201) {
        s.imageMode = (LXImageMode)buttonIndex;
        [_tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:0 inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
    } else if (actionSheet.tag == 202) {
        s.theme = (LXTheme)buttonIndex;
        [_tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:0 inSection:1]] withRowAnimation:UITableViewRowAnimationNone];
    } else if (actionSheet.tag == 203) {
        s.fontSize = (LXFontSize)buttonIndex;
        [_tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:1 inSection:1]] withRowAnimation:UITableViewRowAnimationNone];
    } else if (actionSheet.tag == 204) {
        s.fontFamily = (LXFontFamily)buttonIndex;
        [_tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:2 inSection:1]] withRowAnimation:UITableViewRowAnimationNone];
    }
}

@end
