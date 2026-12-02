#import <UIKit/UIKit.h>
#import "LXBookmarks.h"

@protocol LXBookmarksDelegate <NSObject>
- (void)bookmarksDidSelectURLString:(NSString *)urlString isOffline:(BOOL)isOffline offlineID:(NSString *)offlineID;
@end

@interface LXBookmarksViewController : UIViewController

@property (nonatomic, weak) id<LXBookmarksDelegate> delegate;

- (instancetype)initWithInitialTab:(NSInteger)initialTab;

@end
