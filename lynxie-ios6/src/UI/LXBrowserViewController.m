#import "LXBrowserViewController.h"
#import "LXContentView.h"
#import "LXDownloader.h"
#import "LXBookmarks.h"
#import "LXHistory.h"
#import "LXSettings.h"
#import "LXHTMLParser.h"
#import "NKNet.h"
#import "LXTab.h"
#import "LXIcons.h"
#import "LXTheme.h"
#import "LXLinksListViewController.h"
#import "LXBookmarksViewController.h"
#import "LXTabsViewController.h"
#import "LXSettingsViewController.h"
#import "LXCommon.h"
#import <QuartzCore/QuartzCore.h>

@interface LXBrowserViewController () <
    LXContentViewDelegate,
    LXBookmarksDelegate,
    LXTabsDelegate,
    LXLinksListDelegate,
    UITextFieldDelegate,
    UIActionSheetDelegate
> {
    NSMutableArray *_tabs;
    NSUInteger _activeTabIndex;

    UIView *_topBarView;
    UITextField *_urlField;
    UIButton *_reloadStopBtn;
    UIButton *_linksListBtn;
    UIButton *_readerBtn;

    UIView *_gsmMeterView;
    UILabel *_gsmMeterLabel;

    LXContentView *_contentView;
    UIToolbar *_bottomToolbar;

    UIBarButtonItem *_backItem;
    UIBarButtonItem *_forwardItem;
    UIBarButtonItem *_actionItem;
    UIBarButtonItem *_bookmarksItem;
    UIBarButtonItem *_tabsItem;
    UIBarButtonItem *_settingsItem;

    UIActivityIndicatorView *_spinner;
}
@end

@implementation LXBrowserViewController

@synthesize contentView = _contentView;

- (instancetype)init
{
    self = [super init];
    if (self) {
        _tabs = [NSMutableArray array];
        LXTab *firstTab = [[LXTab alloc] init];
        [_tabs addObject:firstTab];
        _activeTabIndex = 0;
    }
    return self;
}

- (LXTab *)activeTab
{
    if (_activeTabIndex < _tabs.count) {
        return _tabs[_activeTabIndex];
    }
    return nil;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.2 alpha:1.0];

    [self setupTopBar];
    [self setupGSMMeter];
    [self setupContentView];
    [self setupBottomToolbar];

    // Notification for theme / settings changes
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleSettingsChanged)
                                                 name:LXSettingsDidChangeNotification
                                               object:nil];

    // Load initial page (DuckDuckGo Lite)
    [self loadURLString:@"https://html.duckduckgo.com/html/"];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    _topBarView.frame = CGRectMake(0, 0, w, 44);
    _gsmMeterView.frame = CGRectMake(0, 44, w, 22);

    CGFloat tbHeight = 44;
    _bottomToolbar.frame = CGRectMake(0, h - tbHeight, w, tbHeight);

    CGFloat contentY = 66;
    _contentView.frame = CGRectMake(0, contentY, w, h - contentY - tbHeight);
}

- (void)setupTopBar
{
    CGFloat viewW = self.view.bounds.size.width;
    _topBarView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, viewW, 44)];
    _topBarView.backgroundColor = [LXThemeManager navBarTintColor];
    _topBarView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleBottomMargin;

    // Subtle bottom shadow / hairline
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 43, _topBarView.bounds.size.width, 1)];
    line.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.4];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    [_topBarView addSubview:line];

    // Lynx Links button [#] on right
    _linksListBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    _linksListBtn.frame = CGRectMake(_topBarView.bounds.size.width - 42, 6, 36, 32);
    _linksListBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [_linksListBtn setImage:[LXIcons linksListIcon] forState:UIControlStateNormal];
    [_linksListBtn addTarget:self action:@selector(openLinksList) forControlEvents:UIControlEventTouchUpInside];
    [_topBarView addSubview:_linksListBtn];

    // Reader Mode button on left
    _readerBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    _readerBtn.frame = CGRectMake(6, 6, 36, 32);
    [_readerBtn setImage:[LXIcons readerIconActive:[LXSettings sharedSettings].readerMode] forState:UIControlStateNormal];
    [_readerBtn addTarget:self action:@selector(toggleReaderMode) forControlEvents:UIControlEventTouchUpInside];
    [_topBarView addSubview:_readerBtn];

    // URL Field in center
    CGFloat fieldX = 46;
    CGFloat fieldW = _topBarView.bounds.size.width - fieldX - 46;
    _urlField = [[UITextField alloc] initWithFrame:CGRectMake(fieldX, 6, fieldW, 31)];
    _urlField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _urlField.borderStyle = UITextBorderStyleRoundedRect;
    _urlField.font = [UIFont systemFontOfSize:14];
    _urlField.placeholder = L(@"SEARCH_OR_ENTER_URL");
    _urlField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _urlField.autocorrectionType = UITextAutocorrectionTypeNo;
    _urlField.keyboardType = UIKeyboardTypeURL;
    _urlField.returnKeyType = UIReturnKeyGo;
    _urlField.clearButtonMode = UITextFieldViewModeNever;
    _urlField.delegate = self;

    // Reload / Stop button as rightView
    _reloadStopBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    _reloadStopBtn.frame = CGRectMake(0, 0, 28, 28);
    [_reloadStopBtn setImage:[LXIcons reloadIcon] forState:UIControlStateNormal];
    [_reloadStopBtn addTarget:self action:@selector(reloadOrStopAction) forControlEvents:UIControlEventTouchUpInside];
    _urlField.rightView = _reloadStopBtn;
    _urlField.rightViewMode = UITextFieldViewModeUnlessEditing;

    [_topBarView addSubview:_urlField];
    [self.view addSubview:_topBarView];
}

- (void)setupGSMMeter
{
    CGFloat viewW = self.view.bounds.size.width;
    _gsmMeterView = [[UIView alloc] initWithFrame:CGRectMake(0, 44, viewW, 22)];
    _gsmMeterView.backgroundColor = [LXThemeManager gsmBadgeBackgroundColor];
    _gsmMeterView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleBottomMargin;

    _gsmMeterLabel = [[UILabel alloc] initWithFrame:_gsmMeterView.bounds];
    _gsmMeterLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _gsmMeterLabel.backgroundColor = [UIColor clearColor];
    _gsmMeterLabel.textColor = [LXThemeManager gsmBadgeTextColor];
    _gsmMeterLabel.font = [UIFont fontWithName:@"Courier" size:11] ?: [UIFont systemFontOfSize:11];
    _gsmMeterLabel.textAlignment = NSTextAlignmentCenter;
    _gsmMeterLabel.text = @"[GSM] Režim: 0 B  |  Úspora 100%";

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(showTrafficDetails)];
    [_gsmMeterView addGestureRecognizer:tap];
    _gsmMeterView.userInteractionEnabled = YES;

    [_gsmMeterView addSubview:_gsmMeterLabel];
    [self.view addSubview:_gsmMeterView];
}

- (void)setupContentView
{
    CGFloat viewW = self.view.bounds.size.width;
    CGFloat viewH = self.view.bounds.size.height;
    _contentView = [[LXContentView alloc] initWithFrame:CGRectMake(0, 66, viewW, viewH - 110)];
    _contentView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _contentView.delegate = self;
    [self.view addSubview:_contentView];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(_contentView.bounds.size.width / 2.0, _contentView.bounds.size.height / 2.0);
    _spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    _spinner.hidesWhenStopped = YES;
    [_contentView addSubview:_spinner];
}

- (void)setupBottomToolbar
{
    CGFloat viewW = self.view.bounds.size.width;
    CGFloat viewH = self.view.bounds.size.height;
    _bottomToolbar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, viewH - 44, viewW, 44)];
    _bottomToolbar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    _bottomToolbar.tintColor = [LXThemeManager toolBarTintColor];

    _backItem = [[UIBarButtonItem alloc] initWithImage:[LXIcons backIcon]
                                                 style:UIBarButtonItemStylePlain
                                                target:self
                                                action:@selector(goBack)];

    _forwardItem = [[UIBarButtonItem alloc] initWithImage:[LXIcons forwardIcon]
                                                    style:UIBarButtonItemStylePlain
                                                   target:self
                                                   action:@selector(goForward)];

    _actionItem = [[UIBarButtonItem alloc] initWithImage:[LXIcons actionIcon]
                                                   style:UIBarButtonItemStylePlain
                                                  target:self
                                                  action:@selector(openActionMenu)];

    _bookmarksItem = [[UIBarButtonItem alloc] initWithImage:[LXIcons bookmarksIcon]
                                                      style:UIBarButtonItemStylePlain
                                                     target:self
                                                     action:@selector(openBookmarks)];

    _tabsItem = [[UIBarButtonItem alloc] initWithImage:[LXIcons tabsIconWithCount:_tabs.count]
                                                 style:UIBarButtonItemStylePlain
                                                target:self
                                                action:@selector(openTabs)];

    _settingsItem = [[UIBarButtonItem alloc] initWithImage:[LXIcons settingsIcon]
                                                     style:UIBarButtonItemStylePlain
                                                    target:self
                                                    action:@selector(openSettings)];

    UIBarButtonItem *f1 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *f2 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *f3 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *f4 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *f5 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];

    _bottomToolbar.items = @[_backItem, f1, _forwardItem, f2, _actionItem, f3, _bookmarksItem, f4, _tabsItem, f5, _settingsItem];
    [self.view addSubview:_bottomToolbar];

    [self updateNavigationControls];
}

- (void)updateNavigationControls
{
    LXTab *tab = [self activeTab];
    _backItem.enabled = [tab canGoBack];
    _forwardItem.enabled = [tab canGoForward];
    _tabsItem.image = [LXIcons tabsIconWithCount:_tabs.count];

    if (tab.isLoading) {
        [_reloadStopBtn setImage:[LXIcons stopIcon] forState:UIControlStateNormal];
        [_spinner startAnimating];
    } else {
        [_reloadStopBtn setImage:[LXIcons reloadIcon] forState:UIControlStateNormal];
        [_spinner stopAnimating];
    }
}

- (void)handleSettingsChanged
{
    [_readerBtn setImage:[LXIcons readerIconActive:[LXSettings sharedSettings].readerMode] forState:UIControlStateNormal];
    [_contentView refreshAppearance];
}

#pragma mark - Navigation & Actions

- (void)loadURLString:(NSString *)urlString
{
    if (urlString.length == 0) return;
    if (self.presentedViewController) {
        [self dismissViewControllerAnimated:NO completion:NULL];
    }

    NSString *trimmed = [urlString stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSURL *targetURL = nil;

    // Check if it's a URL or search terms
    if ([trimmed hasPrefix:@"http://"] || [trimmed hasPrefix:@"https://"]) {
        targetURL = [NSURL URLWithString:trimmed];
    } else if ([trimmed rangeOfString:@"."].location != NSNotFound && [trimmed rangeOfString:@" "].location == NSNotFound) {
        // Looks like domain, e.g. "frogfind.com" or "wikipedia.org"
        targetURL = [NSURL URLWithString:[NSString stringWithFormat:@"http://%@", trimmed]];
    } else {
        // Search query
        targetURL = [[LXSettings sharedSettings] searchURLForQuery:trimmed];
    }

    if (!targetURL) return;

    LXTab *tab = [self activeTab];
    tab.isLoading = YES;
    [tab recordNavigationToURL:targetURL];
    _urlField.text = targetURL.absoluteString;
    [self updateNavigationControls];

    _gsmMeterLabel.text = @"[GSM] Navazuji TLS 1.3 spojení...";

    [[LXDownloader sharedDownloader] loadURL:targetURL completion:^(LXPageDocument *document, NSError *error) {
        tab.isLoading = NO;
        [self updateNavigationControls];

        if (error) {
            _gsmMeterLabel.text = [NSString stringWithFormat:@"Chyba spojení: %@", error.localizedDescription];
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Chyba sítě"
                                                            message:error.localizedDescription
                                                           delegate:nil
                                                  cancelButtonTitle:L(@"DONE")
                                                  otherButtonTitles:nil];
            [alert show];
            return;
        }

        tab.currentDocument = document;
        tab.title = document.title;
        _urlField.text = document.url.absoluteString;

        // Record in history
        [[LXHistory sharedHistory] addItemWithTitle:document.title url:document.url.absoluteString];

        // Update GSM meter
        _gsmMeterLabel.text = [NSString stringWithFormat:@"[GSM] %@  |  -%@  |  %@",
                               LXFormatBytes(document.downloadedBytes),
                               [document formattedDataSavings],
                               LXFormatDuration(document.loadDuration)];

        [_contentView displayDocument:document];
    }];
}

- (void)loadOfflineID:(NSString *)offlineID urlString:(NSString *)urlString
{
    NSString *html = [[LXBookmarks sharedBookmarks] htmlContentForOfflineID:offlineID];
    if (!html) return;

    LXTab *tab = [self activeTab];
    NSURL *url = [NSURL URLWithString:urlString ?: @"about:offline"];
    LXPageDocument *doc = [LXHTMLParser parseHTML:html baseURL:url settings:[LXSettings sharedSettings]];
    doc.isOffline = YES;
    doc.offlineID = offlineID;

    tab.currentDocument = doc;
    tab.title = doc.title;
    _urlField.text = [NSString stringWithFormat:@"[Offline] %@", doc.title];

    _gsmMeterLabel.text = [NSString stringWithFormat:@"[OFFLINE] %@ z paměti", LXFormatBytes(html.length)];
    [_contentView displayDocument:doc];
    [self updateNavigationControls];
}

- (void)goBack
{
    LXTab *tab = [self activeTab];
    NSURL *u = [tab goBack];
    if (u) {
        [self loadURLString:u.absoluteString];
    }
}

- (void)goForward
{
    LXTab *tab = [self activeTab];
    NSURL *u = [tab goForward];
    if (u) {
        [self loadURLString:u.absoluteString];
    }
}

- (void)reloadOrStopAction
{
    LXTab *tab = [self activeTab];
    if (tab.isLoading) {
        [[LXDownloader sharedDownloader] cancelAll];
        tab.isLoading = NO;
        [self updateNavigationControls];
    } else {
        if (tab.currentURL) {
            [self loadURLString:tab.currentURL.absoluteString];
        }
    }
}

- (void)toggleReaderMode
{
    LXSettings *s = [LXSettings sharedSettings];
    s.readerMode = !s.readerMode;
    [s save];
    [_readerBtn setImage:[LXIcons readerIconActive:s.readerMode] forState:UIControlStateNormal];

    LXTab *tab = [self activeTab];
    if (tab.currentDocument && tab.currentDocument.rawHTML.length > 0) {
        LXPageDocument *doc = [LXHTMLParser parseHTML:tab.currentDocument.rawHTML baseURL:tab.currentURL settings:s];
        doc.originalBytes = tab.currentDocument.originalBytes;
        doc.downloadedBytes = tab.currentDocument.downloadedBytes;
        doc.loadDuration = tab.currentDocument.loadDuration;
        tab.currentDocument = doc;
        [_contentView displayDocument:doc];
    }
}

- (void)openLinksList
{
    LXTab *tab = [self activeTab];
    NSArray *links = tab.currentDocument ? tab.currentDocument.links : [NSArray array];
    LXLinksListViewController *vc = [[LXLinksListViewController alloc] initWithLinks:links pageTitle:tab.title];
    vc.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    if (self.presentedViewController) {
        [self dismissViewControllerAnimated:NO completion:^{
            [self presentViewController:nav animated:YES completion:NULL];
        }];
    } else {
        [self presentViewController:nav animated:YES completion:NULL];
    }
}

- (void)openBookmarks
{
    LXBookmarksViewController *vc = [[LXBookmarksViewController alloc] initWithInitialTab:0];
    vc.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    if (self.presentedViewController) {
        [self dismissViewControllerAnimated:NO completion:^{
            [self presentViewController:nav animated:YES completion:NULL];
        }];
    } else {
        [self presentViewController:nav animated:YES completion:NULL];
    }
}

- (void)openTabs
{
    LXTabsViewController *vc = [[LXTabsViewController alloc] initWithTabs:_tabs activeIndex:_activeTabIndex];
    vc.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    if (self.presentedViewController) {
        [self dismissViewControllerAnimated:NO completion:^{
            [self presentViewController:nav animated:YES completion:NULL];
        }];
    } else {
        [self presentViewController:nav animated:YES completion:NULL];
    }
}

- (void)openSettings
{
    LXSettingsViewController *vc = [[LXSettingsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    if (self.presentedViewController) {
        [self dismissViewControllerAnimated:NO completion:^{
            [self presentViewController:nav animated:YES completion:NULL];
        }];
    } else {
        [self presentViewController:nav animated:YES completion:NULL];
    }
}

- (void)openActionMenu
{
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:([self activeTab].currentURL.absoluteString ?: L(@"APP_NAME"))
                                                       delegate:self
                                              cancelButtonTitle:L(@"CANCEL")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:
                            L(@"OPEN_IN_SAFARI"),
                            L(@"COPY_URL"),
                            L(@"SAVE_OFFLINE"),
                            L(@"LINKS_LIST"),
                            L(@"PAGE_INFO"),
                            nil];
    sheet.tag = 301;
    [sheet showInView:self.view];
}

- (void)showTrafficDetails
{
    LXPageDocument *doc = [self activeTab].currentDocument;
    if (!doc) return;

    NSString *msg = [NSString stringWithFormat:
                     @"URL: %@\n"
                     @"HTTP Status: %ld\n"
                     @"Staženo po síti: %@\n"
                     @"Původní velikost: %@\n"
                     @"Ušetřeno dat: %@\n"
                     @"Doba načtení: %@\n"
                     @"Zabezpečení: TLS 1.2 / 1.3 (mbedTLS)",
                     doc.url.absoluteString ?: @"-",
                     (long)doc.statusCode,
                     LXFormatBytes(doc.downloadedBytes),
                     LXFormatBytes(doc.originalBytes),
                     [doc formattedDataSavings],
                     LXFormatDuration(doc.loadDuration)];

    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"GSM Traffic Details"
                                                    message:msg
                                                   delegate:nil
                                          cancelButtonTitle:L(@"DONE")
                                          otherButtonTitles:nil];
    [alert show];
}

#pragma mark - UIActionSheetDelegate

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == actionSheet.cancelButtonIndex) return;

    LXTab *tab = [self activeTab];
    if (actionSheet.tag == 301) {
        if (buttonIndex == 0) { // Open in Safari
            if (tab.currentURL) {
                [[UIApplication sharedApplication] openURL:tab.currentURL];
            }
        } else if (buttonIndex == 1) { // Copy URL
            if (tab.currentURL) {
                [UIPasteboard generalPasteboard].string = tab.currentURL.absoluteString;
            }
        } else if (buttonIndex == 2) { // Save offline
            if (tab.currentDocument && tab.currentDocument.cleanHTML.length > 0) {
                [[LXBookmarks sharedBookmarks] saveOfflinePageWithTitle:tab.title
                                                                    url:tab.currentURL.absoluteString
                                                              cleanHTML:tab.currentDocument.cleanHTML];
                UIAlertView *al = [[UIAlertView alloc] initWithTitle:L(@"APP_NAME")
                                                             message:L(@"SAVED_OFFLINE_SUCCESS")
                                                            delegate:nil
                                                   cancelButtonTitle:L(@"DONE")
                                                   otherButtonTitles:nil];
                [al show];
            }
        } else if (buttonIndex == 3) { // Links List
            [self openLinksList];
        } else if (buttonIndex == 4) { // Page Info
            [self showTrafficDetails];
        }
    }
}

#pragma mark - UITextFieldDelegate

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [textField resignFirstResponder];
    [self loadURLString:textField.text];
    return YES;
}

#pragma mark - LXContentViewDelegate

- (void)contentView:(LXContentView *)view didSelectLinkURL:(NSURL *)url
{
    [self loadURLString:url.absoluteString];
}

- (void)contentView:(LXContentView *)view didLongPressLinkURL:(NSURL *)url
{
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:url.absoluteString
                                                       delegate:self
                                              cancelButtonTitle:L(@"CANCEL")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:
                            L(@"OPEN_IN_NEW_TAB"),
                            L(@"COPY_URL"),
                            L(@"OPEN_IN_SAFARI"),
                            nil];
    sheet.tag = 302;
    [sheet showInView:self.view];
}

- (void)contentView:(LXContentView *)view didSubmitFormAction:(NSString *)action method:(NSString *)method fields:(NSDictionary *)fields
{
    LXTab *tab = [self activeTab];
    tab.isLoading = YES;
    [self updateNavigationControls];
    _gsmMeterLabel.text = @"[GSM] Odesílám formulář...";

    [[LXDownloader sharedDownloader] submitFormAction:action method:method fields:fields baseURL:tab.currentURL completion:^(LXPageDocument *document, NSError *error) {
        tab.isLoading = NO;
        [self updateNavigationControls];
        if (error) {
            _gsmMeterLabel.text = [NSString stringWithFormat:@"Chyba formuláře: %@", error.localizedDescription];
            return;
        }
        tab.currentDocument = document;
        tab.title = document.title;
        _urlField.text = document.url.absoluteString;
        _gsmMeterLabel.text = [NSString stringWithFormat:@"[GSM] %@  |  -%@  |  %@",
                               LXFormatBytes(document.downloadedBytes),
                               [document formattedDataSavings],
                               LXFormatDuration(document.loadDuration)];
        [_contentView displayDocument:document];
    }];
}

- (void)contentView:(LXContentView *)view didRequestLoadImageWithID:(NSString *)imageID url:(NSURL *)imageURL
{
    _gsmMeterLabel.text = @"[GSM] Stahuji obrázek...";
    [[LXDownloader sharedDownloader] loadImageAtURL:imageURL completion:^(NSData *imageData, NSString *mimeType, NSError *error) {
        if (imageData.length > 0) {
            _gsmMeterLabel.text = [NSString stringWithFormat:@"[GSM] Obrázek načten (+%@)", LXFormatBytes(imageData.length)];
            [_contentView replaceImagePlaceholderWithID:imageID url:imageURL data:imageData mimeType:mimeType];
        } else {
            _gsmMeterLabel.text = @"[GSM] Chyba při stahování obrázku";
        }
    }];
}

- (void)contentView:(LXContentView *)view didRequestLoadImageURL:(NSURL *)imageURL
{
    [self contentView:view didRequestLoadImageWithID:nil url:imageURL];
}

#pragma mark - LXBookmarksDelegate

- (void)bookmarksDidSelectURLString:(NSString *)urlString isOffline:(BOOL)isOffline offlineID:(NSString *)offlineID
{
    if (isOffline && offlineID) {
        [self loadOfflineID:offlineID urlString:urlString];
    } else {
        [self loadURLString:urlString];
    }
}

#pragma mark - LXTabsDelegate

- (void)tabsDidSelectTabIndex:(NSUInteger)index
{
    if (index < _tabs.count) {
        _activeTabIndex = index;
        LXTab *tab = [self activeTab];
        _urlField.text = tab.currentURL ? tab.currentURL.absoluteString : @"";
        [_contentView displayDocument:tab.currentDocument];
        [self updateNavigationControls];
    }
}

- (void)tabsDidCloseTabIndex:(NSUInteger)index
{
    if (index < _tabs.count && _tabs.count > 1) {
        [_tabs removeObjectAtIndex:index];
        if (_activeTabIndex >= _tabs.count) {
            _activeTabIndex = _tabs.count - 1;
        }
        [self tabsDidSelectTabIndex:_activeTabIndex];
    }
}

- (void)tabsDidCreateNewTab
{
    LXTab *newTab = [[LXTab alloc] init];
    [_tabs addObject:newTab];
    _activeTabIndex = _tabs.count - 1;
    [self updateNavigationControls];
    [self loadURLString:@"https://html.duckduckgo.com/html/"];
}

#pragma mark - LXLinksListDelegate

- (void)linksListDidSelectLink:(LXLink *)link
{
    if (link.url) {
        [self loadURLString:link.url.absoluteString];
    }
}

#pragma mark - Remote Testing & Diagnostics

- (void)takeSnapshotToPath:(NSString *)path
{
    UIWindow *win = self.view.window ?: [[UIApplication sharedApplication] keyWindow];
    if (!win) win = [UIApplication sharedApplication].windows.firstObject;

    CGSize winSize = win ? win.bounds.size : self.view.bounds.size;
    UIGraphicsBeginImageContextWithOptions(winSize, YES, 0);
    if (win) {
        [win.layer renderInContext:UIGraphicsGetCurrentContext()];
    } else {
        [self.view.layer renderInContext:UIGraphicsGetCurrentContext()];
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    NSData *png = UIImagePNGRepresentation(img);
    [png writeToFile:path atomically:YES];
    LXLog(@"Saved screenshot snapshot to %@", path);
}

- (void)clickFirstImage
{
    NSString *js = @"(function(){ var a = document.querySelector('a[href*=\"loadimage\"]'); if(a) { a.click(); return 'OK'; } return 'NONE'; })()";
    NSString *res = [_contentView.webView stringByEvaluatingJavaScriptFromString:js];
    LXLog(@"clickFirstImage result: %@", res);
}

- (NSDictionary *)runSelfTestAndSaveLog:(NSString *)logPath
{
    NSMutableDictionary *results = [NSMutableDictionary dictionary];
    results[@"timestamp"] = [[NSDate date] description];
    results[@"os"] = [[UIDevice currentDevice] systemVersion];
    results[@"model"] = [[UIDevice currentDevice] model];

    LXSettings *settings = [LXSettings sharedSettings];

    // Test 1: Parser
    NSString *sampleHTML = @"<html><head><title>Test Page</title></head><body><h1>Hello World</h1><p>Test paragraph with <a href=\"/subpage\">link</a>.</p><img src=\"test.jpg\" alt=\"Test image\"/><script>alert(1);</script></body></html>";
    LXPageDocument *doc = [LXHTMLParser parseHTML:sampleHTML baseURL:[NSURL URLWithString:@"https://example.com/"] settings:settings];

    BOOL parserOk = [doc.title isEqualToString:@"Test Page"] &&
                    doc.links.count == 1 &&
                    [doc.cleanHTML rangeOfString:@"<script>"].location == NSNotFound;
    results[@"test_parser"] = parserOk ? @"PASS" : @"FAIL";
    results[@"extracted_title"] = doc.title ?: @"";
    results[@"extracted_links_count"] = @(doc.links.count);

    // Test 2: Modern Mobile Chrome User-Agent
    settings.userAgent = LXUserAgentChrome;
    NSString *chromeUA = [settings userAgentString];
    BOOL chromeOk = [chromeUA rangeOfString:@"Chrome/125"].location != NSNotFound &&
                    [chromeUA rangeOfString:@"Mobile"].location != NSNotFound;
    results[@"test_user_agent_chrome"] = chromeOk ? @"PASS" : @"FAIL";
    results[@"chrome_user_agent"] = chromeUA ?: @"";

    // Test 3: Simple Styles Support
    NSString *styledHTML = @"<div class=\"card\" style=\"background-color: #fafafa; padding: 12px;\"><p style=\"color: #cc0000; font-weight: bold; text-align: center;\">Notice</p></div>";
    LXPageDocument *sDoc = [LXHTMLParser parseHTML:styledHTML baseURL:[NSURL URLWithString:@"https://example.com/"] settings:settings];
    BOOL stylesOk = [sDoc.cleanHTML rangeOfString:@"style=\"background-color: #fafafa; padding: 12px;\""].location != NSNotFound &&
                    [sDoc.cleanHTML rangeOfString:@"class=\"card\""].location != NSNotFound &&
                    [sDoc.cleanHTML rangeOfString:@"color: #cc0000"].location != NSNotFound;
    results[@"test_simple_styles"] = stylesOk ? @"PASS" : @"FAIL";

    // Test 4: Embedded CSS Sanitization & Preservation
    NSString *cssHTML = @"<html><head><style>body { background: #fff; } @import 'remote.css'; h1 { color: #007aff; }</style></head><body><h1>Title</h1></body></html>";
    LXPageDocument *cDoc = [LXHTMLParser parseHTML:cssHTML baseURL:[NSURL URLWithString:@"https://example.com/"] settings:settings];
    BOOL cssOk = [cDoc.embeddedCSS rangeOfString:@"color: #007aff"].location != NSNotFound &&
                 [cDoc.embeddedCSS rangeOfString:@"@import"].location == NSNotFound;
    results[@"test_embedded_css"] = cssOk ? @"PASS" : @"FAIL";

    // Test 5: Image Tap-to-Load Unique ID & Custom Scheme
    settings.imageMode = LXImageModeTapToLoad;
    NSString *imgHTML = @"<p>Article header</p><img src=\"https://example.com/banner.png\" alt=\"Banner image\"/>";
    LXPageDocument *imgDoc = [LXHTMLParser parseHTML:imgHTML baseURL:[NSURL URLWithString:@"https://example.com/"] settings:settings];
    BOOL imgTagOk = [imgDoc.cleanHTML rangeOfString:@"id=\"lx_img_0\""].location != NSNotFound &&
                    [imgDoc.cleanHTML rangeOfString:@"lynxie-action://loadimage?id=lx_img_0"].location != NSNotFound;
    results[@"test_image_tap_to_load_markup"] = imgTagOk ? @"PASS" : @"FAIL";

    // Test 6: In-place DOM Replacement for Image
    [_contentView displayDocument:imgDoc];
    NSData *dummyGIF = [NSData dataWithBytes:"GIF89a" length:6];
    [_contentView replaceImagePlaceholderWithID:@"lx_img_0" url:[NSURL URLWithString:@"https://example.com/banner.png"] data:dummyGIF mimeType:@"image/gif"];
    BOOL domReplaceOk = [imgDoc.cleanHTML rangeOfString:@"class=\"lx-img-box-loaded\""].location != NSNotFound;
    results[@"test_image_dom_replacement"] = domReplaceOk ? @"PASS" : @"FAIL";

    // Test 7: TLS Network connection via mbedTLS
    CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
    NKResponse *resp = NKGet(@"https://html.duckduckgo.com/html/", @{ @"User-Agent": @"Lynxie/1.0" });
    CFAbsoluteTime t1 = CFAbsoluteTimeGetCurrent() - t0;

    results[@"test_tls_duckduckgo_status"] = @(resp.status);
    results[@"test_tls_duration"] = [NSString stringWithFormat:@"%.3fs", t1];
    results[@"test_tls_bytes"] = @(resp.body.length);
    results[@"test_tls"] = (resp.status == 200 && resp.body.length > 500) ? @"PASS" : @"FAIL";

    // Test 8: Bookmarks & Offline storage
    NSString *offID = [[LXBookmarks sharedBookmarks] saveOfflinePageWithTitle:@"Test Offline" url:@"https://example.com" cleanHTML:@"<p>Offline Hello</p>"];
    NSString *loaded = [[LXBookmarks sharedBookmarks] htmlContentForOfflineID:offID];
    results[@"test_offline_save"] = [loaded isEqualToString:@"<p>Offline Hello</p>"] ? @"PASS" : @"FAIL";

    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:results options:NSJSONWritingPrettyPrinted error:NULL];
    [jsonData writeToFile:logPath atomically:YES];
    LXLog(@"Saved self-test results to %@", logPath);

    return results;
}

@end
