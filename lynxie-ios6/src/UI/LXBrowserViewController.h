#import <UIKit/UIKit.h>
#import "LXContentView.h"

@interface LXBrowserViewController : UIViewController

@property (nonatomic, strong, readonly) LXContentView *contentView;

- (void)loadURLString:(NSString *)urlString;
- (void)loadOfflineID:(NSString *)offlineID urlString:(NSString *)urlString;

- (void)openLinksList;
- (void)openBookmarks;
- (void)openTabs;
- (void)openSettings;
- (void)clickFirstImage;

- (void)takeSnapshotToPath:(NSString *)path;
- (NSDictionary *)runSelfTestAndSaveLog:(NSString *)logPath;

@end
