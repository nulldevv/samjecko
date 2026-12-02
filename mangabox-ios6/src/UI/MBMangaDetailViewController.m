#import "MBMangaDetailViewController.h"
#import "MBReaderViewController.h"
#import "MBIcons.h"
#import <QuartzCore/QuartzCore.h>

@interface MBMangaDetailViewController () {
    UITableView *_tableView;
    UIView *_headerView;
    UIActivityIndicatorView *_spinner;
    NSArray *_chapters;
}
@end

@implementation MBMangaDetailViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.manga.title;
    self.view.backgroundColor = [UIColor colorWithRed:0.92 green:0.92 blue:0.94 alpha:1.0];
    
    [self setupHeaderView];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = _headerView;
    [self.view addSubview:_tableView];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 240);
    _spinner.hidesWhenStopped = YES;
    [self.view addSubview:_spinner];
    
    [_spinner startAnimating];
    [[MBMangaStore sharedStore] fetchChaptersForManga:self.manga completion:^(NSArray *chapters, NSError *error) {
        [_spinner stopAnimating];
        _chapters = chapters ?: @[];
        [_tableView reloadData];
    }];
}

- (void)setupHeaderView {
    CGFloat w = self.view.bounds.size.width;
    _headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 180)];
    _headerView.backgroundColor = [UIColor whiteColor];
    
    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(16, 14, w - 32, 26)];
    titleLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    titleLbl.font = [UIFont boldSystemFontOfSize:17.0];
    titleLbl.textColor = [UIColor blackColor];
    titleLbl.text = self.manga.title;
    [_headerView addSubview:titleLbl];
    
    UILabel *metaLbl = [[UILabel alloc] initWithFrame:CGRectMake(16, 42, w - 32, 20)];
    metaLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    metaLbl.font = [UIFont boldSystemFontOfSize:13.0];
    metaLbl.textColor = [UIColor colorWithRed:0.85 green:0.25 blue:0.2 alpha:1.0];
    metaLbl.text = [NSString stringWithFormat:@"%@ • %@", self.manga.author, self.manga.genre];
    [_headerView addSubview:metaLbl];
    
    UIImageView *starIv = [[UIImageView alloc] initWithImage:[MBIcons starIcon:CGSizeMake(14, 14) color:[UIColor colorWithRed:0.2 green:0.6 blue:0.2 alpha:1.0]]];
    starIv.frame = CGRectMake(16, 66, 14, 14);
    [_headerView addSubview:starIv];

    UILabel *ratingLbl = [[UILabel alloc] initWithFrame:CGRectMake(34, 64, w - 50, 18)];
    ratingLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    ratingLbl.font = [UIFont boldSystemFontOfSize:12.0];
    ratingLbl.textColor = [UIColor colorWithRed:0.2 green:0.6 blue:0.2 alpha:1.0];
    ratingLbl.text = [NSString stringWithFormat:@"%.1f / 10 • %@", self.manga.rating, self.manga.status];
    [_headerView addSubview:ratingLbl];
    
    UITextView *summaryView = [[UITextView alloc] initWithFrame:CGRectMake(12, 86, w - 24, 80)];
    summaryView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    summaryView.font = [UIFont systemFontOfSize:13.0];
    summaryView.textColor = [UIColor darkGrayColor];
    summaryView.editable = NO;
    summaryView.text = self.manga.summary;
    [_headerView addSubview:summaryView];
    
    UIView *div = [[UIView alloc] initWithFrame:CGRectMake(0, 179, w, 1)];
    div.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    div.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1.0];
    [_headerView addSubview:div];
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _chapters.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 48.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"ChapterCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    
    MBChapter *ch = _chapters[indexPath.row];
    cell.textLabel.text = ch.title;
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"[%@] %ldp", ch.language, (long)ch.pageCount];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    MBChapter *ch = _chapters[indexPath.row];
    MBReaderViewController *readerVC = [[MBReaderViewController alloc] init];
    readerVC.manga = self.manga;
    readerVC.chapter = ch;
    readerVC.chapterNumber = indexPath.row + 1;
    [self.navigationController pushViewController:readerVC animated:YES];
}

@end
