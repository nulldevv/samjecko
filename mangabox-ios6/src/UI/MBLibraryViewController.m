#import "MBLibraryViewController.h"
#import "MBManga.h"
#import "MBMangaDetailViewController.h"
#import "NKNet.h"
#import <QuartzCore/QuartzCore.h>

@interface MBLibraryViewController () {
    UITableView *_tableView;
    UISearchBar *_searchBar;
    UIActivityIndicatorView *_spinner;
    NSArray *_displayedManga;
    NSMutableDictionary *_coverCache;
}
@end

@implementation MBLibraryViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Mangie";
    _coverCache = [NSMutableDictionary dictionary];
    
    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.delegate = self;
    _searchBar.tintColor = [UIColor colorWithRed:0.46 green:0.20 blue:0.64 alpha:1.0];
    _searchBar.placeholder = NSLocalizedString(@"SEARCH_PLACEHOLDER", nil);
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = _searchBar;
    [self.view addSubview:_tableView];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 180);
    _spinner.hidesWhenStopped = YES;
    [self.view addSubview:_spinner];
    
    [self loadPopularManga];
}

- (void)loadPopularManga {
    [_spinner startAnimating];
    [[MBMangaStore sharedStore] fetchPopularMangaWithCompletion:^(NSArray *mangaList, NSError *error) {
        [_spinner stopAnimating];
        _displayedManga = mangaList ?: @[];
        [_tableView reloadData];
    }];
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _displayedManga.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 68.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"MangaCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.imageView.layer.cornerRadius = 4.0;
        cell.imageView.layer.masksToBounds = YES;
    }
    
    MBManga *m = _displayedManga[indexPath.row];
    cell.textLabel.text = m.title;
    cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@ • %@", m.author, m.genre, m.status];
    cell.detailTextLabel.textColor = [UIColor darkGrayColor];
    
    if (m.coverUrl.length > 0) {
        UIImage *cached = _coverCache[m.coverUrl];
        if (cached) {
            cell.imageView.image = cached;
        } else {
            cell.imageView.image = nil;
            NSString *cUrl = m.coverUrl;
            NKImage(cUrl, ^(UIImage *img) {
                if (img) {
                    UIGraphicsBeginImageContextWithOptions(CGSizeMake(44, 58), YES, 0.0);
                    [img drawInRect:CGRectMake(0, 0, 44, 58)];
                    UIImage *thumb = UIGraphicsGetImageFromCurrentImageContext();
                    UIGraphicsEndImageContext();
                    if (thumb) {
                        _coverCache[cUrl] = thumb;
                        UITableViewCell *vis = [tableView cellForRowAtIndexPath:indexPath];
                        if (vis) {
                            vis.imageView.image = thumb;
                            [vis setNeedsLayout];
                        }
                    }
                }
            });
        }
    } else {
        cell.imageView.image = nil;
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [_searchBar resignFirstResponder];
    
    MBManga *m = _displayedManga[indexPath.row];
    MBMangaDetailViewController *detailVC = [[MBMangaDetailViewController alloc] init];
    detailVC.manga = m;
    [self.navigationController pushViewController:detailVC animated:YES];
}

#pragma mark - Search Bar

- (void)searchBarTextDidBeginEditing:(UISearchBar *)searchBar {
    [searchBar setShowsCancelButton:YES animated:YES];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    [searchBar setShowsCancelButton:NO animated:YES];
    searchBar.text = @"";
    [self loadPopularManga];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    [searchBar setShowsCancelButton:NO animated:YES];
    if (searchBar.text.length > 0) {
        [_spinner startAnimating];
        [[MBMangaStore sharedStore] searchMangaWithTitle:searchBar.text completion:^(NSArray *mangaList, NSError *error) {
            [_spinner stopAnimating];
            _displayedManga = mangaList ?: @[];
            [_tableView reloadData];
        }];
    }
}

@end
