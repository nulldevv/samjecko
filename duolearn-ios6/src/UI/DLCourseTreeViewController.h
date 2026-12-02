#import <UIKit/UIKit.h>

@interface DLCourseTreeViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate>

- (void)reloadCourseData;

@end
