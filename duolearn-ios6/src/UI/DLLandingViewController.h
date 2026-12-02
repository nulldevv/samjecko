#import <UIKit/UIKit.h>

@interface DLLandingViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UIAlertViewDelegate, UIActionSheetDelegate>

@property (nonatomic, assign) BOOL isModalPicker;
@property (nonatomic, copy) void (^onCourseSelected)(NSString *courseId);

@end
