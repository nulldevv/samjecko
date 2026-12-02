#import "AUExportViewController.h"
#import "AUAccountStore.h"
#import "AUTheme.h"
#import "AUQRHelper.h"
#import "AUHUDView.h"
#import "AUCompatibility.h"
#import <QuartzCore/QuartzCore.h>

@interface AUExportViewController ()

@property (nonatomic, strong) UISegmentedControl *formatControl;
@property (nonatomic, strong) UIView *googleCard;
@property (nonatomic, strong) UIImageView *qrImageView;
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) UILabel *hintLabel;

@end

@implementation AUExportViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    AUDisableExtendedLayout(self);
    
    self.title = NSLocalizedString(@"Export Accounts", @"Title");
    self.view.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Done", @"Done button")
                                                                             style:UIBarButtonItemStyleDone
                                                                            target:self
                                                                            action:@selector(doneTapped:)];
    
    // Format selector
    _formatControl = [[UISegmentedControl alloc] initWithItems:@[
        NSLocalizedString(@"Google Auth", @"Segment Google"),
        NSLocalizedString(@"JSON Backup", @"Segment JSON"),
        NSLocalizedString(@"URI List", @"Segment URIs")
    ]];
    _formatControl.frame = CGRectMake(15, 12, self.view.bounds.size.width - 30, 32);
    _formatControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _formatControl.selectedSegmentIndex = 0;
    [_formatControl addTarget:self action:@selector(formatChanged:) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:_formatControl];
    
    [self setupGoogleCard];
    [self setupTextView];
    [self setupBottomButtons];
    
    [self updateViewForSelectedFormat];
}

- (void)setupGoogleCard {
    CGFloat w = self.view.bounds.size.width;
    _googleCard = [[UIView alloc] initWithFrame:CGRectMake(15, 54, w - 30, 270)];
    _googleCard.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _googleCard.backgroundColor = [[AUTheme sharedTheme] cardBackgroundColor];
    _googleCard.layer.cornerRadius = 8.0f;
    _googleCard.layer.borderWidth = 1.0f;
    _googleCard.layer.borderColor = [[AUTheme sharedTheme] separatorColor].CGColor;
    
    CGFloat qrSize = 180.0f;
    _qrImageView = [[UIImageView alloc] initWithFrame:CGRectMake((_googleCard.bounds.size.width - qrSize) / 2.0f, 15, qrSize, qrSize)];
    _qrImageView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _qrImageView.contentMode = UIViewContentModeScaleAspectFit;
    [_googleCard addSubview:_qrImageView];
    
    _hintLabel = [[UILabel alloc] initWithFrame:CGRectMake(10, 205, _googleCard.bounds.size.width - 20, 55)];
    _hintLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _hintLabel.text = NSLocalizedString(@"Scan this QR code with the official Google Authenticator app on another phone to import all your accounts at once.", @"Google export instructions");
    _hintLabel.font = [UIFont systemFontOfSize:12.0f];
    _hintLabel.textColor = [[AUTheme sharedTheme] secondaryTextColor];
    _hintLabel.textAlignment = UITextAlignmentCenter;
    _hintLabel.numberOfLines = 3;
    [_googleCard addSubview:_hintLabel];
    
    [self.view addSubview:_googleCard];
}

- (void)setupTextView {
    CGFloat w = self.view.bounds.size.width;
    _textView = [[UITextView alloc] initWithFrame:CGRectMake(15, 54, w - 30, 270)];
    _textView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _textView.font = [UIFont fontWithName:@"Courier" size:12.0f] ?: [UIFont systemFontOfSize:12.0f];
    _textView.editable = NO;
    _textView.layer.cornerRadius = 8.0f;
    _textView.layer.borderWidth = 1.0f;
    _textView.layer.borderColor = [[AUTheme sharedTheme] separatorColor].CGColor;
    _textView.hidden = YES;
    [self.view addSubview:_textView];
}

- (void)setupBottomButtons {
    CGFloat w = self.view.bounds.size.width;
    CGFloat y = 335;
    
    UIButton *copyBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"Copy to Clipboard", @"Export button")
                                                               color:[[AUTheme sharedTheme] navBarTintColor]
                                                               frame:CGRectMake(15, y, w - 30, 38)
                                                              target:self
                                                              action:@selector(copyTapped:)];
    [self.view addSubview:copyBtn];
    
    UIButton *saveBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"Save All Backups to Documents", @"Export to docs button")
                                                               color:[UIColor colorWithRed:0.2 green:0.52 blue:0.35 alpha:1.0]
                                                               frame:CGRectMake(15, y + 46, w - 30, 38)
                                                              target:self
                                                              action:@selector(saveToDocumentsTapped:)];
    [self.view addSubview:saveBtn];
}

- (void)updateViewForSelectedFormat {
    NSInteger sel = _formatControl.selectedSegmentIndex;
    if (sel == 0) { // Google Authenticator
        _googleCard.hidden = NO;
        _textView.hidden = YES;
        
        NSString *migrationURL = [[AUAccountStore sharedStore] exportToMigrationURLString];
        _qrImageView.image = [AUQRHelper imageForString:migrationURL targetSize:180.0f];
    } else if (sel == 1) { // JSON
        _googleCard.hidden = YES;
        _textView.hidden = NO;
        _textView.text = [[AUAccountStore sharedStore] exportToJSONString];
    } else { // URI List
        _googleCard.hidden = YES;
        _textView.hidden = NO;
        _textView.text = [[AUAccountStore sharedStore] exportToURIsString];
    }
}

- (void)formatChanged:(UISegmentedControl *)sender {
    [self updateViewForSelectedFormat];
}

- (void)copyTapped:(id)sender {
    NSInteger sel = _formatControl.selectedSegmentIndex;
    NSString *exportText = @"";
    if (sel == 0) {
        exportText = [[AUAccountStore sharedStore] exportToMigrationURLString];
    } else if (sel == 1) {
        exportText = [[AUAccountStore sharedStore] exportToJSONString];
    } else {
        exportText = [[AUAccountStore sharedStore] exportToURIsString];
    }
    
    [UIPasteboard generalPasteboard].string = exportText;
    [AUHUDView showInView:self.view text:NSLocalizedString(@"Copied!", @"HUD copied") detail:nil];
}

- (void)saveToDocumentsTapped:(id)sender {
    NSError *error = nil;
    BOOL success = [[AUAccountStore sharedStore] saveAllBackupsToDocuments:&error];
    if (success) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Saved to Documents", @"Alert title")
                                                        message:NSLocalizedString(@"Files created in Documents folder:\n• authenticator_backup.json\n• google_migration_url.txt\n• accounts_uris.txt\n\nYou can access them using iTunes File Sharing, iFile, Filza, or SSH.", @"Alert message")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Export Error", @"Alert title")
                                                        message:error.localizedDescription ?: NSLocalizedString(@"Failed to write backup files.", @"Error")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
    }
}

- (void)doneTapped:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
