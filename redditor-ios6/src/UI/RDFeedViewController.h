#import <UIKit/UIKit.h>

@interface RDFeedViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, copy) NSString *subreddit;

@end
