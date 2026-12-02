#import "MBReaderViewController.h"
#import "MBIcons.h"
#import "NKNet.h"
#import <QuartzCore/QuartzCore.h>

@interface MBReaderViewController () {
    UIScrollView *_scrollView;
    UIImageView *_pageImageView;
    UIActivityIndicatorView *_spinner;
    NSArray *_pageURLs;
    NSMutableDictionary *_pageCache;
    NSInteger _currentPage;
    NSInteger _totalPages;
    UILabel *_pageLabel;
    UIView *_controlsOverlay;
    BOOL _controlsHidden;
}
@end

@implementation MBReaderViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.chapter.title ?: [NSString stringWithFormat:@"%@ - Ch. %ld", self.manga.title, (long)self.chapterNumber];
    self.view.backgroundColor = [UIColor blackColor];
    
    _currentPage = 1;
    _totalPages = MAX(1, self.chapter.pageCount);
    _controlsHidden = NO;
    _pageCache = [NSMutableDictionary dictionary];
    
    _scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _scrollView.delegate = self;
    _scrollView.minimumZoomScale = 1.0;
    _scrollView.maximumZoomScale = 3.5;
    [self.view addSubview:_scrollView];
    
    _pageImageView = [[UIImageView alloc] initWithFrame:_scrollView.bounds];
    _pageImageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _pageImageView.contentMode = UIViewContentModeScaleAspectFit;
    _pageImageView.userInteractionEnabled = YES;
    [_scrollView addSubview:_pageImageView];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    _spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, self.view.bounds.size.height / 2.0);
    _spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    _spinner.hidesWhenStopped = YES;
    [self.view addSubview:_spinner];
    
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    [_scrollView addGestureRecognizer:tap];
    
    [self setupControlsOverlay];
    [self loadChapterPages];
}

- (void)loadChapterPages {
    if (!self.chapter.chapterId.length) {
        [self renderCurrentPage];
        return;
    }
    [_spinner startAnimating];
    [[MBMangaStore sharedStore] fetchPageURLsForChapter:self.chapter completion:^(NSArray *pageURLs, NSError *error) {
        _pageURLs = pageURLs ?: @[];
        if (_pageURLs.count > 0) {
            _totalPages = _pageURLs.count;
        }
        [self renderCurrentPage];
    }];
}

- (void)setupControlsOverlay {
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    
    _controlsOverlay = [[UIView alloc] initWithFrame:CGRectMake(0, h - 50, w, 50)];
    _controlsOverlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    _controlsOverlay.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.85];
    [self.view addSubview:_controlsOverlay];
    
    _pageLabel = [[UILabel alloc] initWithFrame:CGRectMake((w - 150) / 2.0, 14, 150, 22)];
    _pageLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _pageLabel.backgroundColor = [UIColor clearColor];
    _pageLabel.textColor = [UIColor whiteColor];
    _pageLabel.font = [UIFont boldSystemFontOfSize:14.0];
    _pageLabel.textAlignment = (NSTextAlignment)1;
    [_controlsOverlay addSubview:_pageLabel];
    
    UIButton *prevBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    prevBtn.frame = CGRectMake(16, 8, 92, 34);
    [prevBtn setImage:[MBIcons arrowIcon:CGSizeMake(14, 14) left:YES color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [prevBtn setTitle:[NSString stringWithFormat:@"  %@", NSLocalizedString(@"PREVIOUS_PAGE", nil)] forState:UIControlStateNormal];
    prevBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
    [prevBtn addTarget:self action:@selector(prevPage) forControlEvents:UIControlEventTouchUpInside];
    [_controlsOverlay addSubview:prevBtn];
    
    UIButton *nextBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    nextBtn.frame = CGRectMake(w - 108, 8, 92, 34);
    nextBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [nextBtn setImage:[MBIcons arrowIcon:CGSizeMake(14, 14) left:NO color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [nextBtn setTitle:[NSString stringWithFormat:@"  %@", NSLocalizedString(@"NEXT_PAGE", nil)] forState:UIControlStateNormal];
    nextBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
    [nextBtn addTarget:self action:@selector(nextPage) forControlEvents:UIControlEventTouchUpInside];
    [_controlsOverlay addSubview:nextBtn];
}

- (void)prevPage {
    if (_currentPage > 1) {
        _currentPage--;
        [self renderCurrentPage];
    }
}

- (void)nextPage {
    if (_currentPage < _totalPages) {
        _currentPage++;
        [self renderCurrentPage];
    }
}

- (void)handleTap:(UITapGestureRecognizer *)gesture {
    CGPoint pt = [gesture locationInView:self.view];
    CGFloat w = self.view.bounds.size.width;
    if (pt.x < w * 0.3) {
        [self prevPage];
    } else if (pt.x > w * 0.7) {
        [self nextPage];
    } else {
        _controlsHidden = !_controlsHidden;
        [UIView animateWithDuration:0.25 animations:^{
            self.navigationController.navigationBar.alpha = _controlsHidden ? 0.0 : 1.0;
            _controlsOverlay.alpha = _controlsHidden ? 0.0 : 1.0;
        }];
    }
}

- (void)renderCurrentPage {
    _pageLabel.text = [NSString stringWithFormat:NSLocalizedString(@"PAGE_INDICATOR", nil), (long)_currentPage, (long)_totalPages];
    _scrollView.zoomScale = 1.0;

    if (_pageURLs.count >= (NSUInteger)_currentPage) {
        NSString *urlStr = _pageURLs[_currentPage - 1];
        UIImage *cached = _pageCache[urlStr];
        if (cached) {
            [_spinner stopAnimating];
            _pageImageView.image = cached;
            return;
        }
        [_spinner startAnimating];
        NSInteger expectedPage = _currentPage;
        NKImage(urlStr, ^(UIImage *img) {
            if (img) {
                _pageCache[urlStr] = img;
            }
            if (_currentPage == expectedPage) {
                [_spinner stopAnimating];
                if (img) {
                    _pageImageView.image = img;
                }
            }
        });
        // Preload next page
        if ((NSUInteger)_currentPage < _pageURLs.count) {
            NSString *nextUrl = _pageURLs[_currentPage];
            if (!_pageCache[nextUrl]) {
                NKImage(nextUrl, ^(UIImage *img) {
                    if (img) _pageCache[nextUrl] = img;
                });
            }
        }
    } else {
        [_spinner stopAnimating];
    }
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return _pageImageView;
}

@end
