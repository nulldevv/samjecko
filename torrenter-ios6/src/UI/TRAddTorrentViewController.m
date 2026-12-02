#import "TRAddTorrentViewController.h"
#import "TRTheme.h"
#import "TRCommon.h"
#import "TRTorrentManager.h"
#import "TRHTTPRequest.h"
#import "TRSettings.h"

@interface TRAddTorrentViewController () <UITextViewDelegate> {
    UITextView *_inputView;
    UIButton *_pasteBtn;
    UISwitch *_startImmediatelySwitch;
    UILabel *_switchLabel;
    UIActivityIndicatorView *_spinner;
}
@end

@implementation TRAddTorrentViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Add Torrent");

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancel)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(addTorrent)];

    CGFloat w = self.view.bounds.size.width;

    UILabel *prompt = [[UILabel alloc] initWithFrame:CGRectMake(15, 15, w - 30, 20)];
    prompt.text = L(@"Enter Magnet URI or .torrent URL:");
    prompt.font = [UIFont boldSystemFontOfSize:14];
    prompt.backgroundColor = [UIColor clearColor];
    prompt.textColor = [[TRTheme shared] primaryTextColor];
    [self.view addSubview:prompt];

    _inputView = [[UITextView alloc] initWithFrame:CGRectMake(15, 42, w - 30, 110)];
    _inputView.font = [UIFont systemFontOfSize:13];
    _inputView.layer.cornerRadius = 6.0;
    _inputView.layer.borderColor = [UIColor grayColor].CGColor;
    _inputView.layer.borderWidth = 1.0;
    _inputView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:_inputView];

    _pasteBtn = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _pasteBtn.frame = CGRectMake(15, 162, 160, 36);
    [_pasteBtn setTitle:L(@"Paste from Clipboard") forState:UIControlStateNormal];
    [_pasteBtn addTarget:self action:@selector(pasteClipboard) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_pasteBtn];

    _switchLabel = [[UILabel alloc] initWithFrame:CGRectMake(15, 215, 200, 28)];
    _switchLabel.text = L(@"Start immediately:");
    _switchLabel.font = [UIFont boldSystemFontOfSize:15];
    _switchLabel.backgroundColor = [UIColor clearColor];
    _switchLabel.textColor = [[TRTheme shared] primaryTextColor];
    [self.view addSubview:_switchLabel];

    _startImmediatelySwitch = [[UISwitch alloc] initWithFrame:CGRectMake(w - 95, 215, 79, 27)];
    _startImmediatelySwitch.on = YES;
    _startImmediatelySwitch.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [self.view addSubview:_startImmediatelySwitch];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    _spinner.center = self.view.center;
    _spinner.hidesWhenStopped = YES;
    [self.view addSubview:_spinner];

    [self applyTheme];
}

- (void)applyTheme
{
    self.view.backgroundColor = [[TRTheme shared] backgroundColor];
    _inputView.backgroundColor = [[TRTheme shared] cellBackgroundColor];
    _inputView.textColor = [[TRTheme shared] primaryTextColor];
}

- (void)pasteClipboard
{
    NSString *clip = [UIPasteboard generalPasteboard].string;
    if (clip.length) {
        _inputView.text = [clip stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
}

- (void)cancel
{
    [self dismissModalViewControllerAnimated:YES];
}

- (void)addTorrent
{
    NSString *text = [_inputView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!text.length) {
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Error") message:L(@"Please enter a magnet link or URL") delegate:nil cancelButtonTitle:L(@"OK") otherButtonTitles:nil];
        [av show];
        return;
    }

    if ([text hasPrefix:@"magnet:?"]) {
        NSError *err = nil;
        TRTorrent *t = [[TRTorrentManager sharedManager] addTorrentWithMagnetURI:text savePath:nil error:&err];
        if (err || !t) {
            UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Error") message:err.localizedDescription delegate:nil cancelButtonTitle:L(@"OK") otherButtonTitles:nil];
            [av show];
            return;
        }

        if (_startImmediatelySwitch.on) {
            [[TRTorrentManager sharedManager] startTorrent:t];
        }

        if ([self.delegate respondsToSelector:@selector(didAddTorrentSuccessfully)]) {
            [self.delegate didAddTorrentSuccessfully];
        }
        [self dismissModalViewControllerAnimated:YES];
    } else if ([text hasPrefix:@"http://"] || [text hasPrefix:@"https://"]) {
        // Fetch torrent via HTTP
        [_spinner startAnimating];
        self.view.userInteractionEnabled = NO;

        NSURL *url = [NSURL URLWithString:text];
        BOOL secure = [url.scheme.lowercaseString isEqualToString:@"https"];
        NSInteger port = url.port ? [url.port integerValue] : (secure ? 443 : 80);

        TRHTTPRequest *req = [TRHTTPRequest requestWithMethod:@"GET" host:url.host path:url.path];
        req.port = port;
        req.secure = secure;
        req.connectTimeout = 15;
        req.readTimeout = 30;

        req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
            [self->_spinner stopAnimating];
            self.view.userInteractionEnabled = YES;

            if (error || status != 200 || !body.length) {
                UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Download Failed") message:error.localizedDescription ?: @"HTTP error" delegate:nil cancelButtonTitle:L(@"OK") otherButtonTitles:nil];
                [av show];
                return;
            }

            NSError *addErr = nil;
            TRTorrent *t = [[TRTorrentManager sharedManager] addTorrentWithData:body savePath:nil error:&addErr];
            if (addErr || !t) {
                UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Error") message:addErr.localizedDescription delegate:nil cancelButtonTitle:L(@"OK") otherButtonTitles:nil];
                [av show];
                return;
            }

            if (self->_startImmediatelySwitch.on) {
                [[TRTorrentManager sharedManager] startTorrent:t];
            }

            if ([self.delegate respondsToSelector:@selector(didAddTorrentSuccessfully)]) {
                [self.delegate didAddTorrentSuccessfully];
            }
            [self dismissModalViewControllerAnimated:YES];
        };

        [req start];
    } else {
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Invalid Input") message:L(@"Must be a magnet:? URI or http(s):// .torrent link") delegate:nil cancelButtonTitle:L(@"OK") otherButtonTitles:nil];
        [av show];
    }
}

@end
