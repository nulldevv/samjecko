#import "AUAddAccountViewController.h"
#import "AUAccountStore.h"
#import "AUBase32.h"
#import "AUTheme.h"
#import "AUCompatibility.h"

@interface AUAddAccountViewController ()

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UITextField *nameField;
@property (nonatomic, strong) UITextField *issuerField;
@property (nonatomic, strong) UITextField *secretField;
@property (nonatomic, strong) UISegmentedControl *typeControl;
@property (nonatomic, strong) UISegmentedControl *digitsControl;
@property (nonatomic, strong) UISegmentedControl *algorithmControl;

@end

@implementation AUAddAccountViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    AUDisableExtendedLayout(self);
    
    self.title = NSLocalizedString(@"Add Account", @"Title");
    self.view.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                                                          target:self
                                                                                          action:@selector(cancelTapped:)];
    
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSave
                                                                                            target:self
                                                                                            action:@selector(saveTapped:)];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    _tableView.separatorColor = [[AUTheme sharedTheme] separatorColor];
    
    [self setupControls];
    [self.view addSubview:_tableView];
}

- (void)setupControls {
    _nameField = [[UITextField alloc] initWithFrame:CGRectMake(110, 11, 185, 24)];
    _nameField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _nameField.placeholder = NSLocalizedString(@"user@example.com", @"Placeholder");
    _nameField.textColor = [[AUTheme sharedTheme] primaryTextColor];
    _nameField.autocorrectionType = UITextAutocorrectionTypeNo;
    _nameField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _nameField.delegate = self;
    
    _issuerField = [[UITextField alloc] initWithFrame:CGRectMake(110, 11, 185, 24)];
    _issuerField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _issuerField.placeholder = NSLocalizedString(@"e.g. Google, GitHub", @"Placeholder");
    _issuerField.textColor = [[AUTheme sharedTheme] primaryTextColor];
    _issuerField.autocorrectionType = UITextAutocorrectionTypeNo;
    _issuerField.delegate = self;
    
    _secretField = [[UITextField alloc] initWithFrame:CGRectMake(110, 11, 185, 24)];
    _secretField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _secretField.placeholder = NSLocalizedString(@"Base32 Key", @"Placeholder");
    _secretField.textColor = [[AUTheme sharedTheme] primaryTextColor];
    _secretField.autocorrectionType = UITextAutocorrectionTypeNo;
    _secretField.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    _secretField.delegate = self;
    
    _typeControl = [[UISegmentedControl alloc] initWithItems:@[@"TOTP (Time)", @"HOTP (Counter)"]];
    _typeControl.frame = CGRectMake(110, 7, 185, 30);
    _typeControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _typeControl.selectedSegmentIndex = 0;
    
    _digitsControl = [[UISegmentedControl alloc] initWithItems:@[@"6", @"8"]];
    _digitsControl.frame = CGRectMake(110, 7, 185, 30);
    _digitsControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _digitsControl.selectedSegmentIndex = 0;
    
    _algorithmControl = [[UISegmentedControl alloc] initWithItems:@[@"SHA1", @"SHA256", @"SHA512"]];
    _algorithmControl.frame = CGRectMake(110, 7, 185, 30);
    _algorithmControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _algorithmControl.selectedSegmentIndex = 0;
}

#pragma mark - Table View Data Source & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 3; // Issuer, Name, Secret
    if (section == 1) return 3; // Type, Digits, Algorithm
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return NSLocalizedString(@"Account Details", @"Section title");
    if (section == 1) return NSLocalizedString(@"Security Options", @"Section title");
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellId = @"AUAddCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    
    // Clear subviews that aren't the default textLabel
    for (UIView *sub in cell.contentView.subviews) {
        if (sub != cell.textLabel) {
            [sub removeFromSuperview];
        }
    }
    
    cell.backgroundColor = [[AUTheme sharedTheme] cellBackgroundColor];
    cell.contentView.backgroundColor = [[AUTheme sharedTheme] cellBackgroundColor];
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0f];
    cell.textLabel.textColor = [[AUTheme sharedTheme] primaryTextColor];
    cell.textLabel.shadowColor = [[AUTheme sharedTheme] textShadowColor];
    cell.textLabel.shadowOffset = [[AUTheme sharedTheme] textShadowOffset];
    
    CGFloat inputW = cell.contentView.bounds.size.width - 120;
    if (inputW < 185) inputW = 185;
    
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Service", @"Label");
            _issuerField.frame = CGRectMake(110, 11, inputW, 24);
            [cell.contentView addSubview:_issuerField];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"Account", @"Label");
            _nameField.frame = CGRectMake(110, 11, inputW, 24);
            [cell.contentView addSubview:_nameField];
        } else if (indexPath.row == 2) {
            cell.textLabel.text = NSLocalizedString(@"Key", @"Label");
            _secretField.frame = CGRectMake(110, 11, inputW, 24);
            [cell.contentView addSubview:_secretField];
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Type", @"Label");
            _typeControl.frame = CGRectMake(110, 7, inputW, 30);
            [cell.contentView addSubview:_typeControl];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"Digits", @"Label");
            _digitsControl.frame = CGRectMake(110, 7, inputW, 30);
            [cell.contentView addSubview:_digitsControl];
        } else if (indexPath.row == 2) {
            cell.textLabel.text = NSLocalizedString(@"Hash", @"Label");
            _algorithmControl.frame = CGRectMake(110, 7, inputW, 30);
            [cell.contentView addSubview:_algorithmControl];
        }
    }
    
    return cell;
}

#pragma mark - Actions

- (void)cancelTapped:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)saveTapped:(id)sender {
    NSString *secret = [_secretField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *issuer = [_issuerField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *name = [_nameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    
    if (secret.length == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Missing Key", @"Alert title")
                                                        message:NSLocalizedString(@"Please enter the Base32 secret key.", @"Alert message")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
        return;
    }
    
    NSData *secData = [AUBase32 decodeString:secret];
    if (!secData || secData.length == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Invalid Key", @"Alert title")
                                                        message:NSLocalizedString(@"The secret key contains invalid Base32 characters. It must only contain A-Z and 2-7.", @"Alert message")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
        return;
    }
    
    AUAccount *account = [AUAccount accountWithSecret:secret name:name issuer:issuer];
    account.type = (_typeControl.selectedSegmentIndex == 1) ? AUAccountTypeHOTP : AUAccountTypeTOTP;
    account.digits = (_digitsControl.selectedSegmentIndex == 1) ? 8 : 6;
    
    if (_algorithmControl.selectedSegmentIndex == 1) {
        account.algorithm = AUAlgorithmSHA256;
    } else if (_algorithmControl.selectedSegmentIndex == 2) {
        account.algorithm = AUAlgorithmSHA512;
    } else {
        account.algorithm = AUAlgorithmSHA1;
    }
    
    [[AUAccountStore sharedStore] addAccount:account];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

@end
