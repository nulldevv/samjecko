#import <UIKit/UIKit.h>

@protocol IMSettingsDelegate <NSObject>
- (void)settingsDidUpdate;
@end

@interface IMSettingsViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>

@property (nonatomic, weak) id<IMSettingsDelegate> delegate;

@end
