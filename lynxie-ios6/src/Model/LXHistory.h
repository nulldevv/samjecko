#import <Foundation/Foundation.h>
#import "LXBookmarks.h"

@interface LXHistory : NSObject

+ (instancetype)sharedHistory;

@property (nonatomic, strong, readonly) NSArray *items; // LXBookmarkItem

- (void)addItemWithTitle:(NSString *)title url:(NSString *)urlString;
- (void)clearHistory;
- (void)removeItemAtIndex:(NSUInteger)index;

@end
