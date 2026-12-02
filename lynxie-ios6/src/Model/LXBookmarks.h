#import <Foundation/Foundation.h>

@interface LXBookmarkItem : NSObject

@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *urlString;
@property (nonatomic, strong) NSDate *dateAdded;
@property (nonatomic, assign) BOOL isOffline;
@property (nonatomic, copy) NSString *offlineID;

+ (instancetype)itemWithTitle:(NSString *)title urlString:(NSString *)urlString;
+ (instancetype)itemWithDictionary:(NSDictionary *)dict;
- (NSDictionary *)dictionaryRepresentation;

@end

@interface LXBookmarks : NSObject

+ (instancetype)sharedBookmarks;

@property (nonatomic, strong, readonly) NSArray *bookmarks;    // LXBookmarkItem
@property (nonatomic, strong, readonly) NSArray *offlinePages; // LXBookmarkItem

- (void)addBookmarkWithTitle:(NSString *)title url:(NSString *)urlString;
- (void)removeBookmarkAtIndex:(NSUInteger)index;
- (BOOL)isBookmarkedURL:(NSString *)urlString;

- (NSString *)saveOfflinePageWithTitle:(NSString *)title url:(NSString *)urlString cleanHTML:(NSString *)cleanHTML;
- (void)removeOfflinePageAtIndex:(NSUInteger)index;
- (NSString *)htmlContentForOfflineID:(NSString *)offlineID;

@end
