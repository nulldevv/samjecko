#import "STWidgets.h"
#import "STNHTTPRequest.h"
#import "STScreens.h"
#include "qrcodegen.h"
#import <ImageIO/ImageIO.h>
#import <MediaPlayer/MediaPlayer.h>
#import <objc/runtime.h>
static __weak UIView *STVisibleChoice;
UIView *STDiagnosticChoice(void)
{
    return STVisibleChoice;
}
CGFloat STFeatureFooterHeight(UITableView *table, NSString *text)
{
    if (!text.length)
        return 0;
    return [text sizeWithFont:[UIFont systemFontOfSize:13]
               constrainedToSize:CGSizeMake(MAX(100, table.bounds.size.width - 40), CGFLOAT_MAX)
                   lineBreakMode:UILineBreakModeWordWrap]
               .height +
           24;
}
UIView *STFeatureFooter(UITableView *table, NSString *text)
{
    UIView *view = [[UIView alloc]
        initWithFrame:CGRectMake(0, 0, table.bounds.size.width, STFeatureFooterHeight(table, text))];
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectInset(view.bounds, 20, 10)];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    label.text = text;
    label.numberOfLines = 0;
    label.font = [UIFont systemFontOfSize:13];
    label.textColor = [[ALTheme shared] secondaryTextColor];
    label.shadowColor = nil;
    label.backgroundColor = [UIColor clearColor];
    [view addSubview:label];
    return view;
}

void STInfo(NSString *s)
{
    [ALUtils alertWithTitle:@"Steamie" message:s];
}
UITableViewCell *STRow(UITableView *t, NSString *title, NSString *detail, BOOL arrow)
{
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"feature-row"];
    if (!c)
        c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                                   reuseIdentifier:@"feature-row"];
    [[ALTheme shared] styleCell:c];
    c.textLabel.font = [UIFont boldSystemFontOfSize:15];
    c.textLabel.text = title;
    c.textLabel.numberOfLines = 2;
    c.detailTextLabel.text = detail;
    c.detailTextLabel.numberOfLines = 2;
    c.imageView.image = nil;
    c.accessoryView = nil;
    c.accessoryType = arrow ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    return c;
}
@interface STChoice : NSObject <UIAlertViewDelegate, UIActionSheetDelegate>
@property(nonatomic, copy) void (^selected)(NSInteger);
@property(nonatomic, copy) void (^accepted)(NSString *);
@property(nonatomic) NSUInteger count;
@end
@implementation STChoice
- (void)actionSheet:(UIActionSheet *)s clickedButtonAtIndex:(NSInteger)i
{
    if (STVisibleChoice == s)
        STVisibleChoice = nil;
    void (^block)(NSInteger) = self.selected;
    if (i >= 0 && (NSUInteger)i < self.count && block)
        block(i);
    objc_setAssociatedObject(s, @selector(actionSheet:clickedButtonAtIndex:), nil,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (void)alertView:(UIAlertView *)a clickedButtonAtIndex:(NSInteger)i
{
    if (STVisibleChoice == a)
        STVisibleChoice = nil;
    void (^block)(NSString *) = self.accepted;
    NSString *text = [a textFieldAtIndex:0].text;
    if (i == 1 && block)
        block(text ?: @"");
    objc_setAssociatedObject(a, @selector(alertView:clickedButtonAtIndex:), nil,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@end
@interface STComposeController : UIViewController
@property(nonatomic, copy) NSString *initial;
@property(nonatomic, copy) void (^accepted)(NSString *);
@property(nonatomic, strong) UITextView *editor;
@end
@implementation STComposeController
- (void)loadView
{
    self.editor = [[UITextView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.editor.font = [UIFont systemFontOfSize:16];
    self.editor.backgroundColor = [[ALTheme shared] cardColor];
    self.editor.textColor = [[ALTheme shared] primaryTextColor];
    self.editor.keyboardAppearance =
        [ALTheme shared].isDark ? UIKeyboardAppearanceAlert : UIKeyboardAppearanceDefault;
    self.editor.text = self.initial ?: @"";
    self.view = self.editor;
}
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                      target:self
                                                      action:@selector(cancel)];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Save / send", @"Uložit / odeslat")
                                         style:UIBarButtonItemStyleDone
                                        target:self
                                        action:@selector(done)];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(keyboard:)
                                                 name:UIKeyboardWillChangeFrameNotification
                                               object:nil];
}
- (void)keyboard:(NSNotification *)n
{
    CGRect frame = [self.view convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue]
                                 fromView:nil];
    CGRect intersection = CGRectIntersection(self.view.bounds, frame);
    UIEdgeInsets inset = UIEdgeInsetsMake(0, 0, CGRectIsNull(intersection) ? 0 : intersection.size.height, 0);
    self.editor.contentInset = inset;
    self.editor.scrollIndicatorInsets = inset;
}
- (void)cancel
{
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)done
{
    if (self.editor.text.length > 4000)
    {
        STInfo(STText(@"Maximum length is 4000 characters.", @"Nejvýše 4000 znaků."));
        return;
    }
    void (^accepted)(NSString *) = self.accepted;
    NSString *text = [self.editor.text copy];
    [self dismissViewControllerAnimated:YES
                             completion:^{
                                 if (accepted)
                                     accepted(text);
                             }];
}
- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
@end
void STChoose(UIViewController *vc, NSString *title, NSArray *choices, void (^block)(NSInteger))
{
    STChoice *delegate = [STChoice new];
    delegate.selected = block;
    delegate.count = choices.count;
    UIActionSheet *s = [[UIActionSheet alloc] initWithTitle:title
                                                   delegate:delegate
                                          cancelButtonTitle:nil
                                     destructiveButtonTitle:nil
                                          otherButtonTitles:nil];
    for (NSString *name in choices)
        [s addButtonWithTitle:name];
    [s addButtonWithTitle:STText(@"Cancel", @"Zrušit")];
    s.cancelButtonIndex = (NSInteger)choices.count;
    STVisibleChoice = s;
    objc_setAssociatedObject(s, @selector(actionSheet:clickedButtonAtIndex:), delegate,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad)
        [s showFromRect:CGRectMake(vc.view.bounds.size.width / 2, 20, 1, 1) inView:vc.view animated:YES];
    else
        [s showInView:vc.view];
}
void STPrompt(UIViewController *vc, NSString *title, NSString *value, BOOL multiline,
              void (^block)(NSString *))
{
    if (multiline)
    {
        STComposeController *c = [STComposeController new];
        c.title = title;
        c.initial = value;
        c.accepted = block;
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:c];
        [[ALTheme shared] applyToNavigationBar:nav.navigationBar];
        [vc presentViewController:nav animated:YES completion:nil];
        return;
    }

    STChoice *delegate = [STChoice new];
    delegate.accepted = block;
    UIAlertView *a = [[UIAlertView alloc] initWithTitle:title
                                                message:nil
                                               delegate:delegate
                                      cancelButtonTitle:STText(@"Cancel", @"Zrušit")
                                      otherButtonTitles:STText(@"OK", @"OK"), nil];
    a.alertViewStyle = UIAlertViewStylePlainTextInput;
    STVisibleChoice = a;
    [a textFieldAtIndex:0].text = value;
    [a textFieldAtIndex:0].autocorrectionType = UITextAutocorrectionTypeNo;
    objc_setAssociatedObject(a, @selector(alertView:clickedButtonAtIndex:), delegate,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [a show];
}
void STOpenGame(UIViewController *vc, NSDictionary *g)
{
    STGameController *c = [[STGameController alloc] initWithStyle:UITableViewStyleGrouped];
    c.game = g;
    [vc.navigationController pushViewController:c animated:YES];
}
void STOpenText(UIViewController *vc, NSString *title, NSString *text)
{
    STTextController *c = [STTextController new];
    c.title = title;
    c.text = text;
    [vc.navigationController pushViewController:c animated:YES];
}

@implementation STImageView
- (void)loadURL:(NSString *)url
{
    url = STSafeURL(url);
    if ([url isEqualToString:self.imageURL])
        return;
    [self.loadTask cancel];
    self.imageURL = url;
    self.image = [[ALTheme shared] thumbnailPlaceholder];
    if (!url)
        return;
    static NSCache *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cache = [NSCache new];
        cache.totalCostLimit = 12 * 1024 * 1024;
    });
    NSString *key = [url stringByAppendingString:self.fullSize ? @"#full" : @"#small"];
    UIImage *im = [cache objectForKey:key];
    if (im)
    {
        self.image = im;
        return;
    }
    NSData *disk = [NSData dataWithContentsOfFile:[STData imagePath:url]];
    if (disk.length)
    {
        UIImage *cached = [self decode:disk];
        if (cached)
        {
            self.image = cached;
            [cache setObject:cached forKey:key cost:(NSUInteger)(cached.size.width * cached.size.height * 4)];
            return;
        }
    }
    if (!self.fullSize && [[NSUserDefaults standardUserDefaults] objectForKey:@"SteamLoadImages"] &&
        ![[NSUserDefaults standardUserDefaults] boolForKey:@"SteamLoadImages"])
        return;
    __weak STImageView *weak = self;
    self.loadTask = [STNHTTP
               get:url
           headers:nil
        completion:^(NSInteger status, NSData *body, NSDictionary *h, NSError *e) {
            if (e || status != 200 || body.length > 8 * 1024 * 1024 || ![weak.imageURL isEqualToString:url])
                return;
            UIImage *image = [weak decode:body];
            if (!image)
                return;
            [body writeToFile:[STData imagePath:url] atomically:YES];
            [STData pruneImages];
            [cache setObject:image forKey:key cost:(NSUInteger)(image.size.width * image.size.height * 4)];
            weak.image = image;
        }];
}
- (UIImage *)decode:(NSData *)data
{
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (!source)
        return nil;
    NSInteger limit = self.fullSize ? ([STData lowData] ? 768 : 1536) : ([STData lowData] ? 256 : 600);
    CGImageRef ref = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef) @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways : @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize : @(limit),
        (id)kCGImageSourceCreateThumbnailWithTransform : @YES
    });
    UIImage *image = ref ? [UIImage imageWithCGImage:ref] : nil;
    if (ref)
        CGImageRelease(ref);
    CFRelease(source);
    return image;
}
- (void)dealloc
{
    [self.loadTask cancel];
}
@end

@implementation STTextController
- (void)loadView
{
    UITextView *t = [[UITextView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    t.editable = NO;
    t.font = [UIFont systemFontOfSize:16];
    t.textColor = [[ALTheme shared] primaryTextColor];
    t.backgroundColor = [[ALTheme shared] backgroundColor];
    t.dataDetectorTypes = UIDataDetectorTypeLink;
    t.text = self.text ?: @"";
    self.view = t;
}
@end

@interface STGalleryController () <UIScrollViewDelegate>
@property(nonatomic, strong) UIScrollView *zoom;
@property(nonatomic, strong) STImageView *image;
@end
@implementation STGalleryController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    self.zoom = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    self.zoom.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.zoom.delegate = self;
    self.zoom.minimumZoomScale = 1;
    self.zoom.maximumZoomScale = 4;
    self.image = [STImageView new];
    self.image.fullSize = YES;
    self.image.contentMode = UIViewContentModeScaleAspectFit;
    [self.zoom addSubview:self.image];
    [self.view addSubview:self.zoom];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Next", @"Další")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(next)];
    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Back", @"Zpět")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(back)];
    [self show];
}
- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    if (self.zoom.zoomScale == 1)
    {
        self.image.frame = self.zoom.bounds;
        self.zoom.contentSize = self.zoom.bounds.size;
    }
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)s
{
    return self.image;
}
- (void)show
{
    if (!self.images.count)
        return;
    self.index %= self.images.count;
    id value = self.images[self.index];
    NSDictionary *d = STNDict(value);
    NSString *url = STNStr(value) ?: STNStr(d[@"path_full"]) ?: STNStr(d[@"url"]);
    [self.zoom setZoomScale:1 animated:NO];
    [self.image loadURL:url];
    self.title = [NSString
        stringWithFormat:@"%lu / %lu", (unsigned long)self.index + 1, (unsigned long)self.images.count];
}
- (void)next
{
    self.index++;
    [self show];
}
- (void)back
{
    [self.navigationController popViewControllerAnimated:YES];
}
@end

@interface STVideoController ()
@property(nonatomic, strong) UILabel *status;
@property(atomic, strong) STNHTTPRequest *request;
@property(atomic) BOOL cancelled;
@property(nonatomic, copy) NSString *file;
@property(nonatomic, strong) MPMoviePlayerViewController *player;
@end
@implementation STVideoController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Trailer", @"Trailer");
    self.view.backgroundColor = [[ALTheme shared] backgroundColor];
    self.status = [[UILabel alloc] initWithFrame:CGRectInset(self.view.bounds, 20, 50)];
    self.status.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.status.backgroundColor = [UIColor clearColor];
    self.status.textColor = [[ALTheme shared] primaryTextColor];
    self.status.numberOfLines = 0;
    self.status.textAlignment = UITextAlignmentCenter;
    self.status.text = STText(@"Downloading a compatible trailer…", @"Stahuji kompatibilní trailer…");
    [self.view addSubview:self.status];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                      target:self
                                                      action:@selector(cancel)];
    self.file = [NSTemporaryDirectory()
        stringByAppendingPathComponent:[NSString stringWithFormat:@"steamie-trailer-%08X.mp4", arc4random()]];
    NSString *url = STSafeURL(self.videoURL);
    if (!url)
    {
        self.status.text =
            STText(@"This trailer has no compatible MP4 source.", @"Trailer nemá kompatibilní MP4 zdroj.");
        return;
    }
    __weak STVideoController *weak = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        STVideoController *self = weak;
        if (!self)
            return;
        NSError *error = nil;
        NSInteger status = 0;
        NSString *target = url;
        BOOL done = NO;
        for (int redirect = 0; redirect < 5 && !self.cancelled; redirect++)
        {
            STNHTTPRequest *r = [[STNHTTPRequest alloc] initWithMethod:@"GET"
                                                                   URL:[NSURL URLWithString:target]];
            self.request = r;
            r.verifyTLS = YES;
            r.readTimeout = 60;
            r.noCompression = YES;
            __block NSFileHandle *handle = nil;
            __block NSError *fileError = nil;
            __block NSError *requestError = nil;
            __block NSUInteger bytes = 0;
            NSUInteger cap = ([STData lowData] ? 32 : 160) * 1024 * 1024;
            __block double last = 0;
            r.onHeaders = ^(NSInteger code, NSDictionary *h) {
                if (code == 200)
                {
                    [[NSFileManager defaultManager] createFileAtPath:self.file contents:nil attributes:nil];
                    handle = [NSFileHandle fileHandleForWritingAtPath:self.file];
                    if (!handle)
                        fileError =
                            ALMakeError(-28, STText(@"Cannot save trailer. Check free space.",
                                                    @"Trailer nelze uložit. Zkontroluj volné místo."));
                }
            };
            r.onData = ^(NSData *data) {
                if (!handle || fileError)
                    return;
                bytes += data.length;
                if (bytes > cap)
                {
                    fileError = ALMakeError(-28, STText(@"Trailer exceeds the download limit. Disable Data "
                                                        @"Saver or choose another trailer.",
                                                        @"Trailer překračuje limit stahování. Vypni úsporný "
                                                        @"režim nebo zvol jiný trailer."));
                    [r cancel];
                    return;
                }
                @try
                {
                    [handle writeData:data];
                }
                @catch (NSException *ex)
                {
                    fileError = ALMakeError(-28, STText(@"Could not write trailer to storage.",
                                                        @"Trailer se nepodařilo uložit."));
                    [r cancel];
                }
                double now = [[NSDate date] timeIntervalSince1970];
                if (now - last > .4)
                {
                    last = now;
                    dispatch_async(dispatch_get_main_queue(), ^{
                        weak.status.text = [NSString stringWithFormat:STText(@"Downloading trailer: %.1f MB",
                                                                             @"Stahování traileru: %.1f MB"),
                                                                      bytes / 1048576.];
                    });
                }
            };
            r.onComplete = ^(NSError *e) {
                requestError = e;
            };
            [r runSynchronously];
            r.onHeaders = nil;
            r.onData = nil;
            r.onComplete = nil;
            self.request = nil;
            [handle closeFile];
            status = r.statusCode;
            error = fileError ?: requestError;
            if (!error && status >= 300 && status < 400)
            {
                NSString *next = r.responseHeaders[@"location"];
                target = STSafeURL([[[NSURL URLWithString:next relativeToURL:[NSURL URLWithString:target]]
                    absoluteURL] absoluteString]);
                if (target)
                    continue;
            }
            if (status == 200 && !error && bytes > 0)
            {
                done = YES;
                break;
            }
            if (!error)
                error = ALMakeError(
                    -28, STText(@"The trailer could not be downloaded.", @"Trailer se nepodařilo stáhnout."));
            break;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.cancelled)
            {
                [[NSFileManager defaultManager] removeItemAtPath:self.file error:NULL];
                return;
            }
            if (!done)
            {
                self.status.text = error.localizedDescription
                                       ?: STText(@"The trailer is unavailable.", @"Trailer není dostupný.");
                return;
            }
            self.player =
                [[MPMoviePlayerViewController alloc] initWithContentURL:[NSURL fileURLWithPath:self.file]];
            if (!self.player)
            {
                self.status.text = STText(@"The system video player is unavailable on this device.",
                                          @"Systémový přehrávač videa na tomto zařízení není dostupný.");
                [[NSFileManager defaultManager] removeItemAtPath:self.file error:NULL];
                return;
            }
            [[NSNotificationCenter defaultCenter] addObserver:self
                                                     selector:@selector(finished:)
                                                         name:MPMoviePlayerPlaybackDidFinishNotification
                                                       object:self.player.moviePlayer];
            [self presentViewController:self.player
                               animated:YES
                             completion:^{
                                 [self.player.moviePlayer play];
                             }];
        });
    });
}
- (void)finished:(NSNotification *)n
{
    [self.player.moviePlayer stop];
    [self dismissViewControllerAnimated:YES
                             completion:^{
                                 self.player = nil;
                                 [[NSFileManager defaultManager] removeItemAtPath:self.file error:NULL];
                             }];
    self.status.text = [n.userInfo[MPMoviePlayerPlaybackDidFinishReasonUserInfoKey] integerValue] ==
                               MPMovieFinishReasonPlaybackError
                           ? STText(@"This device could not decode the trailer.",
                                    @"Zařízení nedokázalo přehrát formát traileru.")
                           : STText(@"Trailer finished.", @"Trailer skončil.");
}
- (void)cancel
{
    self.cancelled = YES;
    [self.request cancel];
    [self.player.moviePlayer stop];
    [[NSFileManager defaultManager] removeItemAtPath:self.file error:NULL];
    [self.navigationController popViewControllerAnimated:YES];
}
- (void)viewWillDisappear:(BOOL)a
{
    [super viewWillDisappear:a];
    if (self.isMovingFromParentViewController)
    {
        self.cancelled = YES;
        [self.request cancel];
        [[NSFileManager defaultManager] removeItemAtPath:self.file error:NULL];
    }
}
- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [self.request cancel];
}
@end

@implementation STLinkController
- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = STText(@"Continue on Steam", @"Pokračovat na Steamu");
    self.view.backgroundColor = [[ALTheme shared] backgroundColor];
    NSString *url = STSafeURL(self.url);
    if (!url)
        return;
    uint8_t temp[qrcodegen_BUFFER_LEN_MAX], qr[qrcodegen_BUFFER_LEN_MAX];
    if (qrcodegen_encodeText(url.UTF8String, temp, qr, qrcodegen_Ecc_MEDIUM, 1, 20, qrcodegen_Mask_AUTO,
                             true))
    {
        int n = qrcodegen_getSize(qr);
        UIGraphicsBeginImageContext(CGSizeMake((n + 8) * 5, (n + 8) * 5));
        [[UIColor whiteColor] setFill];
        UIRectFill(CGRectMake(0, 0, (n + 8) * 5, (n + 8) * 5));
        [[UIColor blackColor] setFill];
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
                if (qrcodegen_getModule(qr, x, y))
                    UIRectFill(CGRectMake((x + 4) * 5, (y + 4) * 5, 5, 5));
        UIImageView *image = [[UIImageView alloc] initWithImage:UIGraphicsGetImageFromCurrentImageContext()];
        UIGraphicsEndImageContext();
        image.frame = CGRectMake((self.view.bounds.size.width - 240) / 2, 25, 240, 240);
        image.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
        image.contentMode = UIViewContentModeScaleAspectFit;
        [self.view addSubview:image];
    }
    UILabel *label =
        [[UILabel alloc] initWithFrame:CGRectMake(20, 280, self.view.bounds.size.width - 40, 100)];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    label.numberOfLines = 0;
    label.font = [UIFont systemFontOfSize:15];
    label.backgroundColor = [UIColor clearColor];
    label.textColor = [[ALTheme shared] primaryTextColor];
    label.textAlignment = UITextAlignmentCenter;
    label.text = STText(@"Scan on a modern phone and sign in to the same Steam account. The QR contains only "
                        @"the official URL, never your login. Complete purchases on Steam.",
                        @"Naskenuj na novějším telefonu a přihlas se ke stejnému účtu. QR obsahuje jen "
                        @"oficiální odkaz, nikdy přihlašovací údaje. Nákup dokonči na Steamu.");
    [self.view addSubview:label];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:STText(@"Open", @"Otevřít")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(open)];
}
- (void)open
{
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:self.url]];
}
@end
