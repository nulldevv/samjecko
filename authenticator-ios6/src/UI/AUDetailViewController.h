#import <UIKit/UIKit.h>
#import "AUAccount.h"

@interface AUDetailViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate>

- (instancetype)initWithAccount:(AUAccount *)account;

@end
