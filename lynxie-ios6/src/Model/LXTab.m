#import "LXTab.h"

@interface LXTab () {
    NSMutableArray *_history;
    NSInteger _historyIndex;
}
@end

@implementation LXTab

- (instancetype)init
{
    self = [super init];
    if (self) {
        _tabID = [NSString stringWithFormat:@"tab_%lu_%d", (unsigned long)[[NSDate date] timeIntervalSince1970], arc4random() % 1000];
        _history = [NSMutableArray array];
        _historyIndex = -1;
        _title = @"Nový panel";
    }
    return self;
}

- (BOOL)canGoBack
{
    return _historyIndex > 0;
}

- (BOOL)canGoForward
{
    return _historyIndex >= 0 && _historyIndex < (NSInteger)_history.count - 1;
}

- (NSURL *)goBack
{
    if ([self canGoBack]) {
        _historyIndex--;
        _currentURL = _history[_historyIndex];
        return _currentURL;
    }
    return nil;
}

- (NSURL *)goForward
{
    if ([self canGoForward]) {
        _historyIndex++;
        _currentURL = _history[_historyIndex];
        return _currentURL;
    }
    return nil;
}

- (void)recordNavigationToURL:(NSURL *)url
{
    if (!url) return;
    _currentURL = url;
    if (_historyIndex >= 0 && _historyIndex < (NSInteger)_history.count - 1) {
        // truncate forward history
        [_history removeObjectsInRange:NSMakeRange(_historyIndex + 1, _history.count - (_historyIndex + 1))];
    }
    [_history addObject:url];
    _historyIndex = (NSInteger)_history.count - 1;
}

@end
