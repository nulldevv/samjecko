// WPLyricsViewController.m - Modal/flip sheet displaying synchronized or plain lyrics.
#import "WPLyricsViewController.h"
#import "WPClient.h"
#import "WPTheme.h"
#import "WPCommon.h"

@interface WPLyricsViewController () <UITableViewDataSource, UITableViewDelegate> {
    UITableView *_tableView;
    UITextView *_textView;
    UILabel *_emptyLabel;
    NSInteger _activeLineIndex;
}
@end

@implementation WPLyricsViewController

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.title = L(@"Lyrics");
    self.view.backgroundColor = [WPTheme charcoalColor];

    UIBarButtonItem *doneItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Done")
                                                                 style:UIBarButtonItemStyleDone
                                                                target:self
                                                                action:@selector(handleDone)];
    self.navigationItem.rightBarButtonItem = doneItem;

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor clearColor];
    _tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];

    _textView = [[UITextView alloc] initWithFrame:CGRectInset(self.view.bounds, 16, 16)];
    _textView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _textView.backgroundColor = [UIColor clearColor];
    _textView.textColor = [WPTheme textPrimaryColor];
    _textView.font = [UIFont systemFontOfSize:16.0];
    _textView.editable = NO;
    _textView.hidden = YES;
    [self.view addSubview:_textView];

    _emptyLabel = [[UILabel alloc] initWithFrame:self.view.bounds];
    _emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _emptyLabel.backgroundColor = [UIColor clearColor];
    _emptyLabel.textColor = [WPTheme textSecondaryColor];
    _emptyLabel.font = [UIFont italicSystemFontOfSize:16.0];
    _emptyLabel.textAlignment = UITextAlignmentCenter;
    _emptyLabel.numberOfLines = 0;
    _emptyLabel.text = L(@"No Lyrics Available");
    _emptyLabel.hidden = YES;
    [self.view addSubview:_emptyLabel];

    _activeLineIndex = -1;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadData)
                                                 name:WPLyricsDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handlePositionUpdate)
                                                 name:WPPlayerStatusDidChangeNotification
                                               object:nil];

    [self reloadData];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)handleDone
{
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)reloadData
{
    WPLyrics *lyrics = [WPClient sharedClient].currentLyrics;
    if (!lyrics || [lyrics.lines count] == 0) {
        _tableView.hidden = YES;
        _textView.hidden = YES;
        _emptyLabel.hidden = NO;
        return;
    }

    _emptyLabel.hidden = YES;
    if (lyrics.isSynced) {
        _textView.hidden = YES;
        _tableView.hidden = NO;
        [_tableView reloadData];
        [self handlePositionUpdate];
    } else {
        _tableView.hidden = YES;
        _textView.hidden = NO;
        _textView.text = lyrics.rawLyrics;
    }
}

- (void)handlePositionUpdate
{
    WPLyrics *lyrics = [WPClient sharedClient].currentLyrics;
    if (!lyrics || !lyrics.isSynced) return;

    NSInteger pos = [WPClient sharedClient].playerStatus.positionMs;
    NSInteger active = [lyrics activeLineIndexForPositionMs:pos];
    if (active != _activeLineIndex && active >= 0 && active < (NSInteger)[lyrics.lines count]) {
        _activeLineIndex = active;
        [_tableView reloadData];
        NSIndexPath *ip = [NSIndexPath indexPathForRow:active inSection:0];
        [_tableView scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
    }
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    WPLyrics *lyrics = [WPClient sharedClient].currentLyrics;
    return lyrics ? [lyrics.lines count] : 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"LyricLineCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
        cell.backgroundColor = [UIColor clearColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.textAlignment = UITextAlignmentCenter;
        cell.textLabel.numberOfLines = 0;
    }

    WPLyrics *lyrics = [WPClient sharedClient].currentLyrics;
    WPLyricsLine *line = lyrics.lines[indexPath.row];
    cell.textLabel.text = line.text;

    if (indexPath.row == _activeLineIndex) {
        cell.textLabel.textColor = [WPTheme amberColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:18.0];
    } else {
        cell.textLabel.textColor = [WPTheme textSecondaryColor];
        cell.textLabel.font = [UIFont systemFontOfSize:15.0];
    }

    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 38.0;
}

@end
