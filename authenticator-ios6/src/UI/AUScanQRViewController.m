#import "AUScanQRViewController.h"
#import "AUURIParser.h"
#import "AUAccountStore.h"
#import "AUTheme.h"
#import "AUCompatibility.h"
#import <AudioToolbox/AudioToolbox.h>
#import <QuartzCore/QuartzCore.h>

@interface AUScanQRViewController () <AVCaptureMetadataOutputObjectsDelegate>

@property (nonatomic, strong) AVCaptureSession *captureSession;
@property (nonatomic, strong) AVCaptureVideoPreviewLayer *previewLayer;
@property (nonatomic, strong) UIView *viewfinderOverlay;
@property (nonatomic, strong) UIView *fallbackView;
@property (nonatomic, strong) UITextView *fallbackTextView;
@property (nonatomic, assign) BOOL didDetectCode;

@end

@implementation AUScanQRViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    AUDisableExtendedLayout(self);
    
    self.title = NSLocalizedString(@"Scan QR Code", @"Title");
    self.view.backgroundColor = [UIColor blackColor];
    
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                                                          target:self
                                                                                          action:@selector(cancelTapped:)];
    
    BOOL hasNativeQR = (NSClassFromString(@"AVCaptureMetadataOutput") != nil);
    BOOL hasCamera = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo] != nil;
    
    if (hasNativeQR && hasCamera) {
        [self setupCameraScanner];
    } else {
        [self setupFallbackView];
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.captureSession && ![self.captureSession isRunning]) {
        [self.captureSession startRunning];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.captureSession && [self.captureSession isRunning]) {
        [self.captureSession stopRunning];
    }
}

- (void)setupCameraScanner {
    NSError *error = nil;
    AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
    AVCaptureDeviceInput *input = [AVCaptureDeviceInput deviceInputWithDevice:device error:&error];
    if (!input || error) {
        [self setupFallbackView];
        return;
    }
    
    _captureSession = [[AVCaptureSession alloc] init];
    [_captureSession addInput:input];
    
    AVCaptureMetadataOutput *output = [[AVCaptureMetadataOutput alloc] init];
    [_captureSession addOutput:output];
    
    [output setMetadataObjectsDelegate:self queue:dispatch_get_main_queue()];
    if ([output.availableMetadataObjectTypes containsObject:AVMetadataObjectTypeQRCode]) {
        output.metadataObjectTypes = @[AVMetadataObjectTypeQRCode];
    }
    
    _previewLayer = [AVCaptureVideoPreviewLayer layerWithSession:_captureSession];
    _previewLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    _previewLayer.frame = self.view.bounds;
    [self.view.layer addSublayer:_previewLayer];
    
    // Viewfinder Reticle Overlay
    CGFloat boxSize = 220.0f;
    CGRect boxRect = CGRectMake((self.view.bounds.size.width - boxSize) / 2.0f,
                                (self.view.bounds.size.height - boxSize) / 2.0f - 20,
                                boxSize, boxSize);
    
    _viewfinderOverlay = [[UIView alloc] initWithFrame:boxRect];
    _viewfinderOverlay.layer.borderColor = [UIColor colorWithRed:0.2 green:0.8 blue:0.4 alpha:0.9].CGColor;
    _viewfinderOverlay.layer.borderWidth = 2.0f;
    _viewfinderOverlay.layer.cornerRadius = 10.0f;
    _viewfinderOverlay.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.05];
    [self.view addSubview:_viewfinderOverlay];
    
    UILabel *prompt = [[UILabel alloc] initWithFrame:CGRectMake(20, CGRectGetMaxY(boxRect) + 20, self.view.bounds.size.width - 40, 40)];
    prompt.text = NSLocalizedString(@"Point camera at the QR code", @"Scanner instruction");
    prompt.textColor = [UIColor whiteColor];
    prompt.font = [UIFont boldSystemFontOfSize:14.0f];
    prompt.textAlignment = UITextAlignmentCenter;
    prompt.backgroundColor = [UIColor clearColor];
    prompt.shadowColor = [UIColor blackColor];
    prompt.shadowOffset = CGSizeMake(0, 1);
    [self.view addSubview:prompt];
    
    // Paste button at bottom
    UIButton *pasteBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"Paste from Clipboard", @"Scanner paste button")
                                                                color:[[AUTheme sharedTheme] navBarTintColor]
                                                                frame:CGRectMake(40, self.view.bounds.size.height - 65, self.view.bounds.size.width - 80, 42)
                                                               target:self
                                                               action:@selector(pasteTapped:)];
    pasteBtn.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:pasteBtn];
}

- (void)setupFallbackView {
    _fallbackView = [[UIView alloc] initWithFrame:self.view.bounds];
    _fallbackView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _fallbackView.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(20, 25, self.view.bounds.size.width - 40, 310)];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    card.backgroundColor = [[AUTheme sharedTheme] cardBackgroundColor];
    card.layer.cornerRadius = 10.0f;
    card.layer.borderWidth = 1.0f;
    card.layer.borderColor = [[AUTheme sharedTheme] separatorColor].CGColor;
    
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(15, 15, card.bounds.size.width - 30, 24)];
    title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    title.text = NSLocalizedString(@"Import or Paste QR Code", @"Fallback scanner title");
    title.font = [UIFont boldSystemFontOfSize:16.0f];
    title.textColor = [[AUTheme sharedTheme] primaryTextColor];
    title.textAlignment = UITextAlignmentCenter;
    [card addSubview:title];
    
    UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(15, 42, card.bounds.size.width - 30, 44)];
    desc.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    desc.text = NSLocalizedString(@"Paste your otpauth:// link, Google Authenticator migration payload, or raw secret key below:", @"Fallback scanner description");
    desc.font = [UIFont systemFontOfSize:12.0f];
    desc.textColor = [[AUTheme sharedTheme] secondaryTextColor];
    desc.textAlignment = UITextAlignmentCenter;
    desc.numberOfLines = 2;
    [card addSubview:desc];
    
    _fallbackTextView = [[UITextView alloc] initWithFrame:CGRectMake(15, 92, card.bounds.size.width - 30, 110)];
    _fallbackTextView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _fallbackTextView.font = [UIFont fontWithName:@"Courier" size:12.0f] ?: [UIFont systemFontOfSize:12.0f];
    _fallbackTextView.layer.cornerRadius = 6.0f;
    _fallbackTextView.layer.borderWidth = 1.0f;
    _fallbackTextView.layer.borderColor = [UIColor colorWithWhite:0.75 alpha:1.0].CGColor;
    [card addSubview:_fallbackTextView];
    
    UIButton *pasteBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"Paste from Clipboard", @"Button")
                                                                color:[[AUTheme sharedTheme] navBarTintColor]
                                                                frame:CGRectMake(15, 215, card.bounds.size.width - 30, 38)
                                                               target:self
                                                               action:@selector(pasteTapped:)];
    [card addSubview:pasteBtn];
    
    UIButton *submitBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"Process Text", @"Button")
                                                                 color:[UIColor colorWithRed:0.2 green:0.55 blue:0.35 alpha:1.0]
                                                                 frame:CGRectMake(15, 260, card.bounds.size.width - 30, 38)
                                                                target:self
                                                                action:@selector(processManualText:)];
    [card addSubview:submitBtn];
    
    [_fallbackView addSubview:card];
    [self.view addSubview:_fallbackView];
}

#pragma mark - AVCaptureMetadataOutputObjectsDelegate

- (void)captureOutput:(AVCaptureOutput *)captureOutput didOutputMetadataObjects:(NSArray *)metadataObjects fromConnection:(AVCaptureConnection *)connection {
    if (_didDetectCode) return;
    
    for (AVMetadataObject *metadata in metadataObjects) {
        if ([metadata.type isEqualToString:AVMetadataObjectTypeQRCode]) {
            AVMetadataMachineReadableCodeObject *codeObj = (AVMetadataMachineReadableCodeObject *)metadata;
            NSString *val = codeObj.stringValue;
            if (val.length > 0) {
                _didDetectCode = YES;
                AudioServicesPlaySystemSound(1057); // Barcode scan beep sound
                [self processDetectedString:val];
                break;
            }
        }
    }
}

- (void)processDetectedString:(NSString *)string {
    NSError *error = nil;
    NSArray<AUAccount *> *imported = [AUURIParser parseAccountsFromText:string error:&error];
    if (imported.count > 0) {
        NSUInteger count = [[AUAccountStore sharedStore] addAccounts:imported];
        NSString *msg = [NSString stringWithFormat:NSLocalizedString(@"Imported %lu account(s)!", @"Count message"), (unsigned long)count];
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Success", @"Alert title")
                                                        message:msg
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
        [self dismissViewControllerAnimated:YES completion:nil];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Unrecognized QR Code", @"Alert title")
                                                        message:NSLocalizedString(@"This QR code does not contain a valid OTP key or Google Authenticator payload.", @"Alert message")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
        _didDetectCode = NO; // allow trying again
    }
}

#pragma mark - Actions

- (void)cancelTapped:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)pasteTapped:(id)sender {
    NSString *pasteStr = [UIPasteboard generalPasteboard].string;
    if (pasteStr.length > 0) {
        if (_fallbackTextView) {
            _fallbackTextView.text = pasteStr;
        }
        [self processDetectedString:pasteStr];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Clipboard Empty", @"Alert title")
                                                        message:NSLocalizedString(@"No text found in clipboard.", @"Alert message")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
    }
}

- (void)processManualText:(id)sender {
    NSString *txt = _fallbackTextView.text;
    if (txt.length > 0) {
        [self processDetectedString:txt];
    }
}

@end
