#import "LXBookmarks.h"
#import "LXCommon.h"

@implementation LXBookmarkItem

+ (instancetype)itemWithTitle:(NSString *)title urlString:(NSString *)urlString
{
    LXBookmarkItem *item = [[LXBookmarkItem alloc] init];
    item.title = title.length > 0 ? title : urlString;
    item.urlString = urlString;
    item.dateAdded = [NSDate date];
    return item;
}

+ (instancetype)itemWithDictionary:(NSDictionary *)dict
{
    LXBookmarkItem *item = [[LXBookmarkItem alloc] init];
    item.title = dict[@"title"] ?: @"";
    item.urlString = dict[@"url"] ?: @"";
    item.dateAdded = dict[@"date"] ? [NSDate dateWithTimeIntervalSince1970:[dict[@"date"] doubleValue]] : [NSDate date];
    item.isOffline = [dict[@"isOffline"] boolValue];
    item.offlineID = dict[@"offlineID"];
    return item;
}

- (NSDictionary *)dictionaryRepresentation
{
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    d[@"title"] = _title ?: @"";
    d[@"url"] = _urlString ?: @"";
    d[@"date"] = @([_dateAdded timeIntervalSince1970]);
    d[@"isOffline"] = @(_isOffline);
    if (_offlineID) d[@"offlineID"] = _offlineID;
    return d;
}

@end

@interface LXBookmarks () {
    NSMutableArray *_bookmarksList;
    NSMutableArray *_offlineList;
}
@end

@implementation LXBookmarks

+ (instancetype)sharedBookmarks
{
    static LXBookmarks *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LXBookmarks alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _bookmarksList = [NSMutableArray array];
        _offlineList = [NSMutableArray array];
        [self loadData];
    }
    return self;
}

- (NSString *)bookmarksPlistPath
{
    return [LXDocumentsDirectory() stringByAppendingPathComponent:@"Bookmarks.plist"];
}

- (NSString *)offlinePlistPath
{
    return [LXDocumentsDirectory() stringByAppendingPathComponent:@"OfflinePages.plist"];
}

- (void)loadData
{
    NSArray *rawBM = [NSArray arrayWithContentsOfFile:[self bookmarksPlistPath]];
    if (rawBM) {
        for (NSDictionary *d in rawBM) {
            [_bookmarksList addObject:[LXBookmarkItem itemWithDictionary:d]];
        }
    } else {
        // Pre-populate with essential GSM-friendly / text web portals
        [_bookmarksList addObject:[LXBookmarkItem itemWithTitle:@"DuckDuckGo Lite" urlString:@"https://html.duckduckgo.com/html/"]];
        [_bookmarksList addObject:[LXBookmarkItem itemWithTitle:@"FrogFind (Vintage Search)" urlString:@"http://frogfind.com/"]];
        [_bookmarksList addObject:[LXBookmarkItem itemWithTitle:@"Wiby (Lightweight Web)" urlString:@"https://wiby.me/"]];
        [_bookmarksList addObject:[LXBookmarkItem itemWithTitle:@"Wikipedia Mobile" urlString:@"https://en.m.wikipedia.org/"]];
        [_bookmarksList addObject:[LXBookmarkItem itemWithTitle:@"Hacker News (YCombinator)" urlString:@"https://news.ycombinator.com/"]];
        [_bookmarksList addObject:[LXBookmarkItem itemWithTitle:@"NPR Text Only" urlString:@"https://text.npr.org/"]];
        [_bookmarksList addObject:[LXBookmarkItem itemWithTitle:@"CNN Lite" urlString:@"https://lite.cnn.com/"]];
        [_bookmarksList addObject:[LXBookmarkItem itemWithTitle:@"BBC News" urlString:@"https://www.bbc.com/news"]];
        [self saveBookmarks];
    }

    NSArray *rawOff = [NSArray arrayWithContentsOfFile:[self offlinePlistPath]];
    if (rawOff) {
        for (NSDictionary *d in rawOff) {
            [_offlineList addObject:[LXBookmarkItem itemWithDictionary:d]];
        }
    }
}

- (void)saveBookmarks
{
    NSMutableArray *arr = [NSMutableArray array];
    for (LXBookmarkItem *item in _bookmarksList) {
        [arr addObject:[item dictionaryRepresentation]];
    }
    [arr writeToFile:[self bookmarksPlistPath] atomically:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:LXBookmarksDidChangeNotification object:nil];
}

- (void)saveOfflinePages
{
    NSMutableArray *arr = [NSMutableArray array];
    for (LXBookmarkItem *item in _offlineList) {
        [arr addObject:[item dictionaryRepresentation]];
    }
    [arr writeToFile:[self offlinePlistPath] atomically:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:LXOfflinePagesDidChangeNotification object:nil];
}

- (NSArray *)bookmarks
{
    return [_bookmarksList copy];
}

- (NSArray *)offlinePages
{
    return [_offlineList copy];
}

- (void)addBookmarkWithTitle:(NSString *)title url:(NSString *)urlString
{
    if (!urlString || urlString.length == 0) return;
    for (LXBookmarkItem *item in _bookmarksList) {
        if ([item.urlString isEqualToString:urlString]) return; // already exists
    }
    LXBookmarkItem *item = [LXBookmarkItem itemWithTitle:title urlString:urlString];
    [_bookmarksList insertObject:item atIndex:0];
    [self saveBookmarks];
}

- (void)removeBookmarkAtIndex:(NSUInteger)index
{
    if (index < _bookmarksList.count) {
        [_bookmarksList removeObjectAtIndex:index];
        [self saveBookmarks];
    }
}

- (BOOL)isBookmarkedURL:(NSString *)urlString
{
    for (LXBookmarkItem *item in _bookmarksList) {
        if ([item.urlString isEqualToString:urlString]) return YES;
    }
    return NO;
}

- (NSString *)saveOfflinePageWithTitle:(NSString *)title url:(NSString *)urlString cleanHTML:(NSString *)cleanHTML
{
    NSString *offlineID = [NSString stringWithFormat:@"offline_%lu", (unsigned long)[[NSDate date] timeIntervalSince1970]];
    NSString *filePath = [[LXOfflineDirectory() stringByAppendingPathComponent:offlineID] stringByAppendingPathExtension:@"html"];

    NSError *err = nil;
    [cleanHTML writeToFile:filePath atomically:YES encoding:NSUTF8StringEncoding error:&err];
    if (err) {
        LXLog(@"Failed to save offline page: %@", err);
        return nil;
    }

    LXBookmarkItem *item = [LXBookmarkItem itemWithTitle:title urlString:urlString];
    item.isOffline = YES;
    item.offlineID = offlineID;
    [_offlineList insertObject:item atIndex:0];
    [self saveOfflinePages];
    return offlineID;
}

- (void)removeOfflinePageAtIndex:(NSUInteger)index
{
    if (index < _offlineList.count) {
        LXBookmarkItem *item = _offlineList[index];
        if (item.offlineID) {
            NSString *filePath = [[LXOfflineDirectory() stringByAppendingPathComponent:item.offlineID] stringByAppendingPathExtension:@"html"];
            [[NSFileManager defaultManager] removeItemAtPath:filePath error:NULL];
        }
        [_offlineList removeObjectAtIndex:index];
        [self saveOfflinePages];
    }
}

- (NSString *)htmlContentForOfflineID:(NSString *)offlineID
{
    if (!offlineID) return nil;
    NSString *filePath = [[LXOfflineDirectory() stringByAppendingPathComponent:offlineID] stringByAppendingPathExtension:@"html"];
    return [NSString stringWithContentsOfFile:filePath encoding:NSUTF8StringEncoding error:NULL];
}

@end
