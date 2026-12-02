#import "LXHistory.h"
#import "LXCommon.h"

@interface LXHistory () {
    NSMutableArray *_itemsList;
}
@end

@implementation LXHistory

+ (instancetype)sharedHistory
{
    static LXHistory *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LXHistory alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _itemsList = [NSMutableArray array];
        [self loadHistory];
    }
    return self;
}

- (NSString *)historyPlistPath
{
    return [LXDocumentsDirectory() stringByAppendingPathComponent:@"History.plist"];
}

- (void)loadHistory
{
    NSArray *arr = [NSArray arrayWithContentsOfFile:[self historyPlistPath]];
    if (arr) {
        for (NSDictionary *d in arr) {
            [_itemsList addObject:[LXBookmarkItem itemWithDictionary:d]];
        }
    }
}

- (void)saveHistory
{
    NSMutableArray *arr = [NSMutableArray array];
    // Keep at most 100 recent entries to save memory on 256MB devices
    NSUInteger maxEntries = MIN(_itemsList.count, 100);
    for (NSUInteger i = 0; i < maxEntries; i++) {
        [arr addObject:[_itemsList[i] dictionaryRepresentation]];
    }
    [arr writeToFile:[self historyPlistPath] atomically:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:LXHistoryDidChangeNotification object:nil];
}

- (NSArray *)items
{
    return [_itemsList copy];
}

- (void)addItemWithTitle:(NSString *)title url:(NSString *)urlString
{
    if (!urlString || urlString.length == 0) return;
    // Remove if already present so it bubbles to top
    for (NSInteger i = (NSInteger)_itemsList.count - 1; i >= 0; i--) {
        LXBookmarkItem *it = _itemsList[i];
        if ([it.urlString isEqualToString:urlString]) {
            [_itemsList removeObjectAtIndex:i];
            break;
        }
    }
    LXBookmarkItem *item = [LXBookmarkItem itemWithTitle:title urlString:urlString];
    [_itemsList insertObject:item atIndex:0];
    if (_itemsList.count > 100) {
        [_itemsList removeLastObject];
    }
    [self saveHistory];
}

- (void)removeItemAtIndex:(NSUInteger)index
{
    if (index < _itemsList.count) {
        [_itemsList removeObjectAtIndex:index];
        [self saveHistory];
    }
}

- (void)clearHistory
{
    [_itemsList removeAllObjects];
    [self saveHistory];
}

@end
