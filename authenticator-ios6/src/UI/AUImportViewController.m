#import "AUImportViewController.h"
#import "AUAccountStore.h"
#import "AUURIParser.h"
#import "AUTheme.h"
#import "AUHUDView.h"
#import "AUCompatibility.h"
#import <QuartzCore/QuartzCore.h>

@interface AUImportViewController ()

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UITextView *inputTextView;
@property (nonatomic, strong) NSArray<NSString *> *backupFiles;

@end

@implementation AUImportViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    AUDisableExtendedLayout(self);
    
    self.title = NSLocalizedString(@"Import Accounts", @"Title");
    self.view.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                                                          target:self
                                                                                          action:@selector(cancelTapped:)];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    _tableView.separatorColor = [[AUTheme sharedTheme] separatorColor];
    
    [self setupHeaderView];
    [self.view addSubview:_tableView];
    
    [self refreshFileList];
}

- (void)setupHeaderView {
    CGFloat w = self.view.bounds.size.width;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 220)];
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    
    _inputTextView = [[UITextView alloc] initWithFrame:CGRectMake(15, 12, w - 30, 110)];
    _inputTextView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _inputTextView.font = [UIFont fontWithName:@"Courier" size:12.0f] ?: [UIFont systemFontOfSize:12.0f];
    _inputTextView.layer.cornerRadius = 6.0f;
    _inputTextView.layer.borderWidth = 1.0f;
    _inputTextView.layer.borderColor = [UIColor colorWithWhite:0.75 alpha:1.0].CGColor;
    _inputTextView.delegate = self;
    [header addSubview:_inputTextView];
    
    UIButton *pasteBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"Paste from Clipboard", @"Button")
                                                                color:[[AUTheme sharedTheme] navBarTintColor]
                                                                frame:CGRectMake(15, 132, (w - 40) / 2.0f, 38)
                                                               target:self
                                                               action:@selector(pasteTapped:)];
    pasteBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin;
    [header addSubview:pasteBtn];
    
    UIButton *importBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"Import Text", @"Button")
                                                                 color:[UIColor colorWithRed:0.2 green:0.55 blue:0.35 alpha:1.0]
                                                                 frame:CGRectMake((w - 40) / 2.0f + 25, 132, (w - 40) / 2.0f, 38)
                                                                target:self
                                                                action:@selector(importTextTapped:)];
    importBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin;
    [header addSubview:importBtn];
    
    UILabel *hint = [[UILabel alloc] initWithFrame:CGRectMake(15, 178, w - 30, 36)];
    hint.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    hint.text = NSLocalizedString(@"Supports otpauth-migration://, otpauth://, JSON backups, or raw Base32 secret keys.", @"Import helper note");
    hint.font = [UIFont systemFontOfSize:11.0f];
    hint.textColor = [[AUTheme sharedTheme] secondaryTextColor];
    hint.textAlignment = UITextAlignmentCenter;
    hint.numberOfLines = 2;
    [header addSubview:hint];
    
    _tableView.tableHeaderView = header;
}

- (void)refreshFileList {
    _backupFiles = [[AUAccountStore sharedStore] availableBackupFilesInDocuments];
    [_tableView reloadData];
}

#pragma mark - Table View Data Source & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _backupFiles.count > 0 ? _backupFiles.count : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return NSLocalizedString(@"Files in Documents Folder (iTunes File Sharing)", @"Section title");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellId = @"AUFileCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellId];
    }
    
    if (_backupFiles.count == 0) {
        cell.textLabel.text = NSLocalizedString(@"No backup files found in Documents", @"Empty file message");
        cell.textLabel.textColor = [[AUTheme sharedTheme] secondaryTextColor];
        cell.detailTextLabel.text = NSLocalizedString(@"Drop .json or .txt backups via iTunes or iFile", @"Helper");
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.accessoryType = UITableViewCellAccessoryNone;
    } else {
        NSString *fileName = _backupFiles[indexPath.row];
        cell.textLabel.text = fileName;
        cell.textLabel.textColor = [[AUTheme sharedTheme] primaryTextColor];
        cell.detailTextLabel.text = NSLocalizedString(@"Tap to import accounts from this file", @"Detail");
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_backupFiles.count == 0) return;
    
    NSString *fileName = _backupFiles[indexPath.row];
    NSError *error = nil;
    NSArray<AUAccount *> *imported = [[AUAccountStore sharedStore] importFromFileInDocuments:fileName error:&error];
    
    if (imported.count > 0) {
        NSUInteger added = [[AUAccountStore sharedStore] addAccounts:imported];
        NSString *msg = [NSString stringWithFormat:NSLocalizedString(@"Imported %lu account(s) from %@!", @"Import success message"), (unsigned long)added, fileName];
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Import Successful", @"Alert title")
                                                        message:msg
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
        [self dismissViewControllerAnimated:YES completion:nil];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Import Failed", @"Alert title")
                                                        message:error.localizedDescription ?: NSLocalizedString(@"Could not parse accounts from selected file.", @"Error")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
    }
}

#pragma mark - Actions

- (void)cancelTapped:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)pasteTapped:(id)sender {
    NSString *p = [UIPasteboard generalPasteboard].string;
    if (p.length > 0) {
        _inputTextView.text = p;
    } else {
        [AUHUDView showInView:self.view text:NSLocalizedString(@"Clipboard Empty", @"HUD") detail:nil];
    }
}

- (void)importTextTapped:(id)sender {
    NSString *txt = _inputTextView.text;
    if (!txt || txt.length == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Empty Input", @"Alert title")
                                                        message:NSLocalizedString(@"Please paste text or an export link into the text box.", @"Alert message")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
        return;
    }
    
    NSError *error = nil;
    NSArray<AUAccount *> *imported = [AUURIParser parseAccountsFromText:txt error:&error];
    if (imported.count > 0) {
        NSUInteger added = [[AUAccountStore sharedStore] addAccounts:imported];
        NSString *msg = [NSString stringWithFormat:NSLocalizedString(@"Successfully imported %lu account(s)!", @"Count msg"), (unsigned long)added];
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Import Complete", @"Alert title")
                                                        message:msg
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
        [self dismissViewControllerAnimated:YES completion:nil];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Import Failed", @"Alert title")
                                                        message:error.localizedDescription ?: NSLocalizedString(@"Unrecognized data format.", @"Error")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
    }
}

@end
