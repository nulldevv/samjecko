#import <UIKit/UIKit.h>
#import "LXLink.h"

@protocol LXLinksListDelegate <NSObject>
- (void)linksListDidSelectLink:(LXLink *)link;
@end

@interface LXLinksListViewController : UIViewController

@property (nonatomic, weak) id<LXLinksListDelegate> delegate;

- (instancetype)initWithLinks:(NSArray *)links pageTitle:(NSString *)pageTitle;

@end
