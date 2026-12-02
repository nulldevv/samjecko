#import "PCRequestDetailViewController.h"
#import "PCCommon.h"
#import "PCTheme.h"
#import "PCHTTPRequest.h"
#import "PCCaptureStore.h"
#import "PCSettings.h"

typedef NS_ENUM(NSInteger, PCDetailTab) {
    PCDetailTabArguments = 0,
    PCDetailTabOverview  = 1,
    PCDetailTabReqBody   = 2,
    PCDetailTabRespBody  = 3,
};

typedef NS_ENUM(NSInteger, PCBodyFormat) {
    PCBodyFormatPretty = 0,
    PCBodyFormatRaw    = 1,
    PCBodyFormatHex    = 2,
};

@interface PCRequestDetailViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) PCRequestRecord *record;
@property (nonatomic, strong) UISegmentedControl *tabSegment;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *bodyContainer;
@property (nonatomic, strong) UISegmentedControl *bodyFormatSegment;
@property (nonatomic, strong) UITextView *bodyTextView;

@property (nonatomic, strong) NSArray *queryArgs;
@property (nonatomic, strong) NSArray *bodyArgs;
@property (nonatomic, strong) NSArray *cookieArgs;
@property (nonatomic, strong) NSArray *links;
@property (nonatomic, strong) NSArray *reqHeaderKeys;
@property (nonatomic, strong) NSArray *respHeaderKeys;
@property (nonatomic) BOOL isReplaying;
@end

@implementation PCRequestDetailViewController

- (instancetype)initWithRecord:(PCRequestRecord *)record
{
    self = [super init];
    if (self) {
        _record = record;
        self.title = [NSString stringWithFormat:@"%@ %@",
                      [record.method length] ? record.method : @"REQ",
                      [record.host length] ? record.host : L(@"detail_title")];
        self.hidesBottomBarWhenPushed = YES;
        [self reloadParsedData];
    }
    return self;
}

- (void)reloadParsedData
{
    _queryArgs = [_record parsedQueryArguments] ?: [NSArray array];
    _bodyArgs = [_record parsedBodyArguments] ?: [NSArray array];
    _cookieArgs = [_record parsedCookies] ?: [NSArray array];
    _links = [_record discoveredLinks] ?: [NSArray array];
    _reqHeaderKeys = [[_record.requestHeaders allKeys] sortedArrayUsingSelector:@selector(caseInsensitiveCompare:)] ?: [NSArray array];
    _respHeaderKeys = [[_record.responseHeaders allKeys] sortedArrayUsingSelector:@selector(caseInsensitiveCompare:)] ?: [NSArray array];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [RetroUIKit groupedTableBackgroundColor];

    UIBarButtonItem *shareBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction
                                                                              target:self
                                                                              action:@selector(actionButtonTapped:)];
    self.navigationItem.rightBarButtonItem = shareBtn;

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    UIView *headerBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 40)];
    headerBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    headerBar.backgroundColor = [UIColor colorWithRed:0.82f green:0.86f blue:0.91f alpha:1.0f];

    UIView *bottomLine = [[UIView alloc] initWithFrame:CGRectMake(0, 39, w, 1)];
    bottomLine.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    bottomLine.backgroundColor = [UIColor colorWithRed:0.62f green:0.67f blue:0.74f alpha:1.0f];
    [headerBar addSubview:bottomLine];

    NSArray *items = [NSArray arrayWithObjects:
                      L(@"detail_tab_args"),
                      L(@"detail_tab_overview"),
                      L(@"detail_tab_req_body"),
                      L(@"detail_tab_resp_body"), nil];
    _tabSegment = [[UISegmentedControl alloc] initWithItems:items];
    _tabSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _tabSegment.tintColor = [UIColor colorWithRed:0.22f green:0.36f blue:0.56f alpha:1.0f];
    _tabSegment.frame = CGRectMake(8, 5, w - 16, 29);
    _tabSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _tabSegment.selectedSegmentIndex = PCDetailTabArguments;
    [_tabSegment addTarget:self action:@selector(tabChanged:) forControlEvents:UIControlEventValueChanged];
    [headerBar addSubview:_tabSegment];
    [self.view addSubview:headerBar];

    _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 40, w, h - 40) style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.backgroundView = nil;
    _tableView.backgroundColor = [RetroUIKit groupedTableBackgroundColor];
    [self.view addSubview:_tableView];

    // Body container view for Req Body / Resp Body tabs
    _bodyContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 40, w, h - 40)];
    _bodyContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _bodyContainer.backgroundColor = [UIColor colorWithRed:0.95f green:0.96f blue:0.98f alpha:1.0f];
    _bodyContainer.hidden = YES;

    UIView *subToolbar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 38)];
    subToolbar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    subToolbar.backgroundColor = [UIColor colorWithRed:0.86f green:0.89f blue:0.93f alpha:1.0f];

    NSArray *fmtItems = [NSArray arrayWithObjects:L(@"body_pretty"), L(@"body_raw"), L(@"body_hex"), nil];
    _bodyFormatSegment = [[UISegmentedControl alloc] initWithItems:fmtItems];
    _bodyFormatSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _bodyFormatSegment.tintColor = [UIColor colorWithRed:0.22f green:0.36f blue:0.56f alpha:1.0f];
    _bodyFormatSegment.frame = CGRectMake(8, 5, w - 98, 28);
    _bodyFormatSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _bodyFormatSegment.selectedSegmentIndex = PCBodyFormatPretty;
    [_bodyFormatSegment addTarget:self action:@selector(bodyFormatChanged:) forControlEvents:UIControlEventValueChanged];
    [subToolbar addSubview:_bodyFormatSegment];

    UIButton *copyBodyBtn = [RetroUIKit glossyButtonWithTitle:L(@"copy")
                                                         tint:[PCTheme primaryBlue]
                                                       height:28.0f];
    copyBodyBtn.frame = CGRectMake(w - 82, 5, 74, 28);
    copyBodyBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [copyBodyBtn addTarget:self action:@selector(copyCurrentBody) forControlEvents:UIControlEventTouchUpInside];
    [subToolbar addSubview:copyBodyBtn];

    [_bodyContainer addSubview:subToolbar];

    _bodyTextView = [[UITextView alloc] initWithFrame:CGRectMake(0, 38, w, h - 78)];
    _bodyTextView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _bodyTextView.editable = NO;
    _bodyTextView.font = [UIFont fontWithName:@"Courier" size:12.0f] ?: [UIFont systemFontOfSize:12.0f];
    _bodyTextView.textColor = [UIColor colorWithWhite:0.12f alpha:1.0f];
    _bodyTextView.backgroundColor = [UIColor whiteColor];
    [_bodyContainer addSubview:_bodyTextView];

    [self.view addSubview:_bodyContainer];
}

- (void)tabChanged:(id)sender
{
    NSInteger idx = _tabSegment.selectedSegmentIndex;
    if (idx == PCDetailTabArguments || idx == PCDetailTabOverview) {
        _bodyContainer.hidden = YES;
        _tableView.hidden = NO;
        [_tableView reloadData];
    } else {
        _tableView.hidden = YES;
        _bodyContainer.hidden = NO;
        [self updateBodyText];
    }
}

- (void)bodyFormatChanged:(id)sender
{
    [self updateBodyText];
}

- (void)updateBodyText
{
    BOOL isRequest = (_tabSegment.selectedSegmentIndex == PCDetailTabReqBody);
    NSData *data = isRequest ? _record.requestBody : _record.responseBody;
    if (!data || [data length] == 0) {
        _bodyTextView.text = L(@"empty_body");
        return;
    }

    NSInteger fmt = _bodyFormatSegment.selectedSegmentIndex;
    if (fmt == PCBodyFormatPretty) {
        _bodyTextView.text = isRequest ? [_record prettyRequestBody] : [_record prettyResponseBody];
    } else if (fmt == PCBodyFormatRaw) {
        _bodyTextView.text = isRequest ? [_record rawRequestBodyText] : [_record rawResponseBodyText];
    } else {
        _bodyTextView.text = [PCRequestRecord hexDumpForData:data maxBytes:16384];
    }
}

- (void)copyCurrentBody
{
    NSString *txt = _bodyTextView.text ?: @"";
    if ([txt length] > 0) {
        [[UIPasteboard generalPasteboard] setString:txt];
        [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
    }
}

- (void)actionButtonTapped:(id)sender
{
    [RetroUIKit showActionSheetWithTitle:_record.url
                                  inView:self.view
                       cancelButtonTitle:L(@"cancel")
                  destructiveButtonTitle:nil
                       otherButtonTitles:[NSArray arrayWithObjects:
                                          L(@"action_replay_tls"),
                                          L(@"action_open_composer"),
                                          L(@"action_copy_curl"),
                                          L(@"action_copy_url"),
                                          L(@"action_copy_report"),
                                          nil]
                                 handler:^(NSInteger idx) {
        if (idx == 0) {
            [self replayWithModernTLS];
        } else if (idx == 1) {
            [self openInComposer];
        } else if (idx == 2) {
            [[UIPasteboard generalPasteboard] setString:[_record curlCommand]];
            [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
        } else if (idx == 3) {
            [[UIPasteboard generalPasteboard] setString:(_record.url ?: @"")];
            [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
        } else if (idx == 4) {
            [PCEarlierUI presentShareForText:[_record fullTextReport]
                                    fromRect:self.view.bounds
                                      inView:self.view
                              viewController:self];
        }
    }];
}

- (void)openInComposer
{
    [[NSNotificationCenter defaultCenter] postNotificationName:PCOpenRequestInComposerNotification
                                                        object:_record];
    if (self.tabBarController) {
        self.tabBarController.selectedIndex = 2;
    }
}

- (void)replayWithModernTLS
{
    if (_isReplaying) return;
    NSString *host = _record.host;
    if (![host length]) return;

    NSString *rewritten = [[PCSettings sharedSettings] rewrittenHostForHost:host];
    NSString *effectiveHost = [rewritten length] ? rewritten : host;

    _isReplaying = YES;
    [_tableView reloadData];

    BOOL isHTTPS = ([_record.scheme caseInsensitiveCompare:@"https"] == NSOrderedSame) || (_record.port == 443);
    NSString *path = [_record.path length] ? _record.path : @"/";
    if ([_record.queryString length] > 0) {
        path = [NSString stringWithFormat:@"%@?%@", path, _record.queryString];
    }

    PCHTTPRequest *req = [PCHTTPRequest requestWithMethod:(_record.method ?: @"GET")
                                                     host:effectiveHost
                                                     path:path];
    req.secure = isHTTPS;
    req.port = _record.port > 0 ? _record.port : (isHTTPS ? 443 : 80);
    req.verifyTLS = [PCSettings sharedSettings].verifyTLS;
    req.headers = _record.requestHeaders;
    req.body = _record.requestBody;

    NSTimeInterval start = [[NSDate date] timeIntervalSince1970];
    __weak PCRequestDetailViewController *weakSelf = self;
    __weak PCHTTPRequest *weakReq = req;

    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        PCRequestDetailViewController *strongSelf = weakSelf;
        PCHTTPRequest *strongReq = weakReq;
        if (!strongSelf) return;
        strongSelf.isReplaying = NO;

        PCRequestRecord *replayed = [[PCRequestRecord alloc] init];
        replayed.timestamp = start;
        replayed.durationMs = (NSInteger)(([[NSDate date] timeIntervalSince1970] - start) * 1000.0);
        replayed.appBundleId = @"com.ios6.pcapios";
        replayed.appName = @"PCAPiOS (mbedTLS Replay)";
        replayed.captureSource = @"mbedTLS Replay";
        replayed.method = strongSelf.record.method ?: @"GET";
        replayed.url = [NSString stringWithFormat:@"%@://%@%@",
                        isHTTPS ? @"https" : @"http",
                        effectiveHost,
                        path];
        [replayed populateURLComponents];
        replayed.requestHeaders = strongSelf.record.requestHeaders;
        replayed.requestBody = strongSelf.record.requestBody;
        replayed.bytesSent = [strongSelf.record.requestBody length];
        replayed.statusCode = status;
        replayed.responseHeaders = strongReq.responseHeaders ?: [NSDictionary dictionary];
        replayed.responseBody = body;
        replayed.bytesReceived = [body length];
        replayed.tlsVersion = strongReq.tlsVersion ?: (isHTTPS ? @"TLS 1.2 (mbedTLS)" : @"Plain HTTP");
        replayed.tlsSNI = effectiveHost;
        replayed.cipherSuite = strongReq.cipherSuite ?: @"";
        if (error) {
            replayed.errorText = [error localizedDescription];
        }

        [[PCCaptureStore sharedStore] addOrUpdateRecord:replayed];

        strongSelf.record = replayed;
        [strongSelf reloadParsedData];
        [strongSelf.tableView reloadData];
        [strongSelf updateBodyText];

        NSString *msg = error
            ? [NSString stringWithFormat:@"%@: %@", L(@"filter_errors"), [error localizedDescription]]
            : [NSString stringWithFormat:@"HTTP %ld (%@)\nTLS: %@ %@",
               (long)status,
               PCFormatBytes([body length]),
               replayed.tlsVersion ?: @"-",
               replayed.cipherSuite ?: @""];
        [RetroUIKit showAlertWithTitle:L(@"replay_result_title") message:msg];
    };

    [req start];
}

// ============================================================================
// UITableViewDataSource & UITableViewDelegate
// ============================================================================

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    if (_tabSegment.selectedSegmentIndex == PCDetailTabArguments) {
        return 4;
    }
    return 5;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (_tabSegment.selectedSegmentIndex == PCDetailTabArguments) {
        switch (section) {
            case 0: return [NSString stringWithFormat:@"%@ (%lu)", L(@"sec_query_args"), (unsigned long)[_queryArgs count]];
            case 1: return [NSString stringWithFormat:@"%@ (%lu)", L(@"sec_post_args"), (unsigned long)[_bodyArgs count]];
            case 2: return [NSString stringWithFormat:@"%@ (%lu)", L(@"sec_cookies"), (unsigned long)[_cookieArgs count]];
            case 3: return [NSString stringWithFormat:@"%@ (%lu)", L(@"sec_links"), (unsigned long)[_links count]];
            default: return nil;
        }
    } else {
        switch (section) {
            case 0: return L(@"sec_actions");
            case 1: return L(@"sec_summary");
            case 2: return [NSString stringWithFormat:@"%@ (%lu)", L(@"sec_req_headers"), (unsigned long)[_reqHeaderKeys count]];
            case 3: return [NSString stringWithFormat:@"%@ (%lu)", L(@"sec_resp_headers"), (unsigned long)[_respHeaderKeys count]];
            case 4: return L(@"sec_curl");
            default: return nil;
        }
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (_tabSegment.selectedSegmentIndex == PCDetailTabArguments) {
        switch (section) {
            case 0: return [_queryArgs count] ? [_queryArgs count] : 1;
            case 1: return [_bodyArgs count] ? [_bodyArgs count] : 1;
            case 2: return [_cookieArgs count] ? [_cookieArgs count] : 1;
            case 3: return [_links count] ? [_links count] : 1;
            default: return 0;
        }
    } else {
        switch (section) {
            case 0: return 4;
            case 1: return 11;
            case 2: return [_reqHeaderKeys count] ? [_reqHeaderKeys count] : 1;
            case 3: return [_respHeaderKeys count] ? [_respHeaderKeys count] : 1;
            case 4: return 1;
            default: return 0;
        }
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (_tabSegment.selectedSegmentIndex == PCDetailTabOverview && indexPath.section == 4) {
        return 84.0f;
    }
    return 48.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (_tabSegment.selectedSegmentIndex == PCDetailTabArguments) {
        static NSString * const kArgCell = @"PCArgCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kArgCell];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:kArgCell];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:13.0f];
            cell.detailTextLabel.font = [UIFont fontWithName:@"Courier" size:12.0f] ?: [UIFont systemFontOfSize:12.0f];
            cell.detailTextLabel.numberOfLines = 2;
        }
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.textLabel.textColor = [UIColor colorWithRed:0.10f green:0.18f blue:0.32f alpha:1.0f];
        cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.22f alpha:1.0f];

        NSArray *list = nil;
        if (indexPath.section == 0) list = _queryArgs;
        else if (indexPath.section == 1) list = _bodyArgs;
        else if (indexPath.section == 2) list = _cookieArgs;

        if (indexPath.section < 3) {
            if ([list count] == 0) {
                cell.textLabel.text = L(@"empty_args");
                cell.textLabel.textColor = [UIColor grayColor];
                cell.detailTextLabel.text = nil;
            } else {
                PCArgumentItem *item = [list objectAtIndex:indexPath.row];
                cell.textLabel.text = [NSString stringWithFormat:@"%@  [%@]", item.name ?: @"", item.source ?: @""];
                cell.detailTextLabel.text = [item.value length] ? item.value : @"\"\"";
            }
        } else {
            if ([_links count] == 0) {
                cell.textLabel.text = L(@"empty_args");
                cell.textLabel.textColor = [UIColor grayColor];
                cell.detailTextLabel.text = nil;
            } else {
                NSString *link = [_links objectAtIndex:indexPath.row];
                cell.textLabel.text = link;
                cell.detailTextLabel.text = L(@"tap_link_hint");
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
        }
        return cell;
    }

    // Overview Tab
    if (indexPath.section == 0) {
        static NSString * const kActCell = @"PCActionCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kActCell];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:kActCell];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0f];
            cell.textLabel.textAlignment = PCTextAlignmentCenter();
        }
        cell.textLabel.textColor = [PCTheme primaryBlue];
        if (indexPath.row == 0) {
            cell.textLabel.text = _isReplaying ? L(@"action_replaying_tls") : L(@"action_replay_tls");
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"action_open_composer");
        } else if (indexPath.row == 2) {
            cell.textLabel.text = L(@"action_copy_curl");
        } else {
            cell.textLabel.text = [NSString stringWithFormat:L(@"action_redirect_host_fmt"), _record.host ?: @""];
        }
        return cell;
    }

    static NSString * const kMetaCell = @"PCMetaCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kMetaCell];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:kMetaCell];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:12.0f];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13.0f];
        cell.detailTextLabel.numberOfLines = 3;
    }
    cell.textLabel.textColor = [UIColor colorWithRed:0.32f green:0.38f blue:0.48f alpha:1.0f];
    cell.detailTextLabel.textColor = [UIColor blackColor];

    if (indexPath.section == 1) {
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = L(@"meta_app");
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ (%@)",
                                             _record.appName ?: @"App",
                                             _record.appBundleId ?: @"unknown"];
                break;
            case 1:
                cell.textLabel.text = L(@"meta_source");
                cell.detailTextLabel.text = _record.captureSource ?: @"Substrate Hook";
                break;
            case 2:
                cell.textLabel.text = L(@"meta_method_status");
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%@  •  HTTP %ld %@",
                                             _record.method ?: @"GET",
                                             (long)_record.statusCode,
                                             [_record.errorText length] ? _record.errorText : @"(OK)"];
                break;
            case 3:
                cell.textLabel.text = L(@"meta_url");
                cell.detailTextLabel.text = _record.url ?: @"";
                break;
            case 4:
                cell.textLabel.text = L(@"meta_host_port");
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%@:%ld", _record.host ?: @"", (long)_record.port];
                break;
            case 5:
                cell.textLabel.text = L(@"meta_path_query");
                cell.detailTextLabel.text = [_record.queryString length]
                    ? [NSString stringWithFormat:@"%@?%@", _record.path ?: @"/", _record.queryString]
                    : (_record.path ?: @"/");
                break;
            case 6:
                cell.textLabel.text = L(@"meta_tls");
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%@  •  SNI: %@  •  %@",
                                             [_record.tlsVersion length] ? _record.tlsVersion : @"Plaintext",
                                             [_record.tlsSNI length] ? _record.tlsSNI : @"-",
                                             [_record.cipherSuite length] ? _record.cipherSuite : @"-"];
                break;
            case 7:
                cell.textLabel.text = L(@"meta_mime");
                cell.detailTextLabel.text = [_record.mimeType length] ? _record.mimeType : @"-";
                break;
            case 8:
                cell.textLabel.text = L(@"meta_duration");
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld ms", (long)_record.durationMs];
                break;
            case 9:
                cell.textLabel.text = L(@"meta_size");
                cell.detailTextLabel.text = [NSString stringWithFormat:@"TX: %@  •  RX: %@",
                                             PCFormatBytes(_record.bytesSent),
                                             PCFormatBytes(_record.bytesReceived)];
                break;
            case 10: {
                NSDateFormatter *df = [[NSDateFormatter alloc] init];
                [df setDateFormat:@"yyyy-MM-dd HH:mm:ss.SSS"];
                cell.textLabel.text = L(@"meta_timestamp");
                cell.detailTextLabel.text = [df stringFromDate:[NSDate dateWithTimeIntervalSince1970:_record.timestamp]];
                break;
            }
        }
    } else if (indexPath.section == 2) {
        if ([_reqHeaderKeys count] == 0) {
            cell.textLabel.text = L(@"empty_args");
            cell.detailTextLabel.text = nil;
        } else {
            NSString *k = [_reqHeaderKeys objectAtIndex:indexPath.row];
            cell.textLabel.text = k;
            cell.detailTextLabel.text = PCStr([_record.requestHeaders objectForKey:k]);
        }
    } else if (indexPath.section == 3) {
        if ([_respHeaderKeys count] == 0) {
            cell.textLabel.text = L(@"empty_args");
            cell.detailTextLabel.text = nil;
        } else {
            NSString *k = [_respHeaderKeys objectAtIndex:indexPath.row];
            cell.textLabel.text = k;
            cell.detailTextLabel.text = PCStr([_record.responseHeaders objectForKey:k]);
        }
    } else if (indexPath.section == 4) {
        cell.textLabel.text = @"cURL";
        cell.detailTextLabel.text = [_record curlCommand];
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (_tabSegment.selectedSegmentIndex == PCDetailTabArguments) {
        NSArray *list = nil;
        if (indexPath.section == 0) list = _queryArgs;
        else if (indexPath.section == 1) list = _bodyArgs;
        else if (indexPath.section == 2) list = _cookieArgs;

        if (indexPath.section < 3) {
            if (indexPath.row >= (NSInteger)[list count]) return;
            PCArgumentItem *item = [list objectAtIndex:indexPath.row];
            NSString *pair = [NSString stringWithFormat:@"%@=%@", item.name ?: @"", item.value ?: @""];
            [RetroUIKit showActionSheetWithTitle:pair
                                          inView:self.view
                               cancelButtonTitle:L(@"cancel")
                          destructiveButtonTitle:nil
                               otherButtonTitles:[NSArray arrayWithObjects:
                                                  L(@"action_copy_value"),
                                                  L(@"action_copy_key_value"),
                                                  nil]
                                         handler:^(NSInteger idx) {
                if (idx == 0) {
                    [[UIPasteboard generalPasteboard] setString:(item.value ?: @"")];
                    [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
                } else if (idx == 1) {
                    [[UIPasteboard generalPasteboard] setString:pair];
                    [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
                }
            }];
        } else {
            if (indexPath.row >= (NSInteger)[_links count]) return;
            NSString *link = [_links objectAtIndex:indexPath.row];
            [RetroUIKit showActionSheetWithTitle:link
                                          inView:self.view
                               cancelButtonTitle:L(@"cancel")
                          destructiveButtonTitle:nil
                               otherButtonTitles:[NSArray arrayWithObjects:
                                                  L(@"action_copy_url"),
                                                  L(@"action_open_composer"),
                                                  nil]
                                         handler:^(NSInteger idx) {
                if (idx == 0) {
                    [[UIPasteboard generalPasteboard] setString:link];
                    [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
                } else if (idx == 1) {
                    PCRequestRecord *linkRec = [[PCRequestRecord alloc] init];
                    linkRec.method = @"GET";
                    linkRec.url = link;
                    [linkRec populateURLComponents];
                    [[NSNotificationCenter defaultCenter] postNotificationName:PCOpenRequestInComposerNotification
                                                                        object:linkRec];
                    if (self.tabBarController) {
                        self.tabBarController.selectedIndex = 2;
                    }
                }
            }];
        }
        return;
    }

    // Overview Tab actions
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            [self replayWithModernTLS];
        } else if (indexPath.row == 1) {
            [self openInComposer];
        } else if (indexPath.row == 2) {
            [[UIPasteboard generalPasteboard] setString:[_record curlCommand]];
            [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
        } else if (indexPath.row == 3) {
            [self promptHostRewrite];
        }
        return;
    }

    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
    NSString *val = cell.detailTextLabel.text;
    if ([val length] > 0) {
        [[UIPasteboard generalPasteboard] setString:val];
        [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"copied_alert")];
    }
}

- (void)promptHostRewrite
{
    NSString *srcHost = _record.host ?: @"";
    if (![srcHost length]) return;

    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"rewrite_add")
                                                    message:[NSString stringWithFormat:L(@"rewrite_single_msg_fmt"), srcHost]
                                                   delegate:self
                                          cancelButtonTitle:L(@"cancel")
                                          otherButtonTitles:L(@"save_rule"), nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    UITextField *tf = [alert textFieldAtIndex:0];
    tf.placeholder = @"my-revival-server.local";
    tf.text = [[PCSettings sharedSettings] rewrittenHostForHost:srcHost] ?: @"";
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex != alertView.cancelButtonIndex) {
        UITextField *tf = [alertView textFieldAtIndex:0];
        NSString *target = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if ([target length] > 0) {
            [[PCSettings sharedSettings] setRewriteTarget:target forHost:_record.host];
            [RetroUIKit showAlertWithTitle:L(@"rewrite_saved_title")
                                   message:[NSString stringWithFormat:@"%@ -> %@", _record.host, target]];
        }
    }
}

@end
