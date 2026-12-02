#import "RDPostDetailViewController.h"
#import "RDIcons.h"
#import <QuartzCore/QuartzCore.h>

@interface RDPostDetailViewController () {
    UITableView *_tableView;
    NSArray *_comments;
    UIView *_headerView;
    UIActivityIndicatorView *_spinner;
    UIButton *_upvoteBtn;
    UIButton *_downvoteBtn;
    UIButton *_saveBtn;
    UILabel *_scoreLabel;
}
@end

@implementation RDPostDetailViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [NSString stringWithFormat:@"r/%@", self.post.subreddit];
    self.view.backgroundColor = [UIColor colorWithRed:0.94 green:0.94 blue:0.96 alpha:1.0];

    if (!self.post.isSelf && self.post.url.length > 0) {
        UIBarButtonItem *openBtn = [[UIBarButtonItem alloc] initWithTitle:@"Safari"
                                                                    style:UIBarButtonItemStyleBordered
                                                                   target:self
                                                                   action:@selector(openLinkTapped)];
        self.navigationItem.rightBarButtonItem = openBtn;
    }

    [self setupHeaderView];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = _headerView;
    [self.view addSubview:_tableView];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, _headerView.frame.size.height + 40);
    _spinner.hidesWhenStopped = YES;
    [_tableView addSubview:_spinner];
    [_spinner startAnimating];

    [[RDFeedStore sharedStore] fetchCommentsForPost:self.post completion:^(NSArray *comments, NSError *error) {
        [_spinner stopAnimating];
        _comments = comments;
        [_tableView reloadData];
    }];
}

- (void)openLinkTapped {
    if (self.post.url.length > 0) {
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:self.post.url]];
    }
}

- (void)setupHeaderView {
    CGFloat w = self.view.bounds.size.width;
    _headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 220)];
    _headerView.backgroundColor = [UIColor whiteColor];

    // Subreddit & Author
    UILabel *metaLbl = [[UILabel alloc] initWithFrame:CGRectMake(14, 10, w - 28, 18)];
    metaLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    metaLbl.font = [UIFont boldSystemFontOfSize:12.0];
    metaLbl.textColor = [UIColor colorWithRed:0.8 green:0.3 blue:0.1 alpha:1.0];
    metaLbl.text = [NSString stringWithFormat:@"r/%@ • u/%@ • %@", self.post.subreddit, self.post.author, [self.post timeAgo]];
    [_headerView addSubview:metaLbl];

    // Title
    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(14, 30, w - 28, 54)];
    titleLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    titleLbl.font = [UIFont boldSystemFontOfSize:16.0];
    titleLbl.numberOfLines = 0;
    titleLbl.textColor = [UIColor blackColor];
    titleLbl.text = self.post.title;
    [_headerView addSubview:titleLbl];

    // Body / Selftext
    CGFloat bodyY = 88;
    if (self.post.selftext.length > 0) {
        UITextView *bodyText = [[UITextView alloc] initWithFrame:CGRectMake(10, bodyY, w - 20, 110)];
        bodyText.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        bodyText.font = [UIFont systemFontOfSize:14.0];
        bodyText.textColor = [UIColor darkGrayColor];
        bodyText.editable = NO;
        bodyText.text = self.post.selftext;
        bodyText.backgroundColor = [UIColor colorWithRed:0.97 green:0.97 blue:0.98 alpha:1.0];
        bodyText.layer.cornerRadius = 6.0;
        [_headerView addSubview:bodyText];
        bodyY += 120;
    }

    // Interactive Action Row with Vector Icons
    UIView *actionRow = [[UIView alloc] initWithFrame:CGRectMake(10, bodyY, w - 20, 36)];
    actionRow.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    _upvoteBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    _upvoteBtn.frame = CGRectMake(0, 2, 36, 32);
    [_upvoteBtn setImage:[RDIcons upvoteIcon:CGSizeMake(20, 20) active:(self.post.voteState == 1)] forState:UIControlStateNormal];
    [_upvoteBtn addTarget:self action:@selector(upvoteTapped) forControlEvents:UIControlEventTouchUpInside];
    [actionRow addSubview:_upvoteBtn];

    _scoreLabel = [[UILabel alloc] initWithFrame:CGRectMake(38, 2, 64, 32)];
    _scoreLabel.font = [UIFont boldSystemFontOfSize:14.0];
    _scoreLabel.textAlignment = (NSTextAlignment)1;
    _scoreLabel.textColor = self.post.voteState == 1 ? [UIColor orangeColor] : (self.post.voteState == -1 ? [UIColor colorWithRed:0.4 green:0.5 blue:0.9 alpha:1.0] : [UIColor blackColor]);
    _scoreLabel.text = [self.post formattedScore];
    [actionRow addSubview:_scoreLabel];

    _downvoteBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    _downvoteBtn.frame = CGRectMake(104, 2, 36, 32);
    [_downvoteBtn setImage:[RDIcons downvoteIcon:CGSizeMake(20, 20) active:(self.post.voteState == -1)] forState:UIControlStateNormal];
    [_downvoteBtn addTarget:self action:@selector(downvoteTapped) forControlEvents:UIControlEventTouchUpInside];
    [actionRow addSubview:_downvoteBtn];

    _saveBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    _saveBtn.frame = CGRectMake(w - 116, 2, 92, 32);
    _saveBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [_saveBtn setImage:[RDIcons starIcon:CGSizeMake(16, 16) saved:self.post.isSaved] forState:UIControlStateNormal];
    [_saveBtn setTitle:self.post.isSaved ? NSLocalizedString(@"SAVED", nil) : NSLocalizedString(@"SAVE", nil) forState:UIControlStateNormal];
    _saveBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
    [_saveBtn setTitleColor:self.post.isSaved ? [UIColor colorWithRed:0.9 green:0.7 blue:0.0 alpha:1.0] : [UIColor darkGrayColor] forState:UIControlStateNormal];
    [_saveBtn addTarget:self action:@selector(saveTapped) forControlEvents:UIControlEventTouchUpInside];
    [actionRow addSubview:_saveBtn];

    [_headerView addSubview:actionRow];

    // Bottom border
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, bodyY + 42, w, 1)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1.0];
    [_headerView addSubview:line];

    _headerView.frame = CGRectMake(0, 0, w, bodyY + 44);
}

- (void)upvoteTapped {
    NSInteger dir = (self.post.voteState == 1) ? 0 : 1;
    [[RDFeedStore sharedStore] votePost:self.post direction:dir completion:nil];
    _scoreLabel.text = [self.post formattedScore];
    _scoreLabel.textColor = (dir == 1) ? [UIColor orangeColor] : [UIColor blackColor];
    [_upvoteBtn setImage:[RDIcons upvoteIcon:CGSizeMake(20, 20) active:(dir == 1)] forState:UIControlStateNormal];
    [_downvoteBtn setImage:[RDIcons downvoteIcon:CGSizeMake(20, 20) active:NO] forState:UIControlStateNormal];
}

- (void)downvoteTapped {
    NSInteger dir = (self.post.voteState == -1) ? 0 : -1;
    [[RDFeedStore sharedStore] votePost:self.post direction:dir completion:nil];
    _scoreLabel.text = [self.post formattedScore];
    _scoreLabel.textColor = (dir == -1) ? [UIColor colorWithRed:0.4 green:0.5 blue:0.9 alpha:1.0] : [UIColor blackColor];
    [_downvoteBtn setImage:[RDIcons downvoteIcon:CGSizeMake(20, 20) active:(dir == -1)] forState:UIControlStateNormal];
    [_upvoteBtn setImage:[RDIcons upvoteIcon:CGSizeMake(20, 20) active:NO] forState:UIControlStateNormal];
}

- (void)saveTapped {
    [[RDFeedStore sharedStore] toggleSavePost:self.post];
    [_saveBtn setImage:[RDIcons starIcon:CGSizeMake(16, 16) saved:self.post.isSaved] forState:UIControlStateNormal];
    [_saveBtn setTitle:self.post.isSaved ? @"  Saved" : @"  Save" forState:UIControlStateNormal];
    [_saveBtn setTitleColor:self.post.isSaved ? [UIColor colorWithRed:0.9 green:0.7 blue:0.0 alpha:1.0] : [UIColor darkGrayColor] forState:UIControlStateNormal];
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _comments.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    RDComment *c = _comments[indexPath.row];
    CGSize sz = [c.body sizeWithFont:[UIFont systemFontOfSize:13.0] constrainedToSize:CGSizeMake(self.view.bounds.size.width - 30 - (c.depth * 15), 1000) lineBreakMode:NSLineBreakByWordWrapping];
    return MAX(54.0, sz.height + 28.0);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"CommentCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.font = [UIFont boldSystemFontOfSize:12.0];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13.0];
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.textColor = [UIColor colorWithRed:0.1 green:0.1 blue:0.15 alpha:1.0];
    }

    RDComment *c = _comments[indexPath.row];
    NSMutableString *prefix = [NSMutableString string];
    for (int i = 0; i < c.depth; i++) {
        [prefix appendString:@"   | "];
    }

    cell.textLabel.text = [NSString stringWithFormat:@"%@u/%@  (+%@) • %@", prefix, c.author, [c formattedScore], [c timeAgo]];
    cell.textLabel.textColor = [UIColor colorWithRed:0.2 green:0.4 blue:0.75 alpha:1.0];

    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@%@", prefix, c.body];

    return cell;
}

@end
