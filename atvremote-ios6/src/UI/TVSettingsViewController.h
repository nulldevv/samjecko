#import <UIKit/UIKit.h>

@protocol TVSettingsDelegate <NSObject>
- (void)tvSettingsDidUpdate;
@end

@interface TVSettingsViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>

@property (nonatomic, weak) id<TVSettingsDelegate> delegate;

@end
