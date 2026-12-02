#import <UIKit/UIKit.h>
#import "LXTab.h"

@protocol LXTabsDelegate <NSObject>
- (void)tabsDidSelectTabIndex:(NSUInteger)index;
- (void)tabsDidCloseTabIndex:(NSUInteger)index;
- (void)tabsDidCreateNewTab;
@end

@interface LXTabsViewController : UIViewController

@property (nonatomic, weak) id<LXTabsDelegate> delegate;

- (instancetype)initWithTabs:(NSArray *)tabs activeIndex:(NSUInteger)activeIndex;

@end
