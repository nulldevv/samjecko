#import <UIKit/UIKit.h>
#import "RDPost.h"

@interface RDPostDetailViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) RDPost *post;

@end
