#import <UIKit/UIKit.h>
#import "TVPadView.h"
#import "TVTouchpadView.h"
#import "TVSettingsViewController.h"

@interface TVMainViewController : UIViewController <TVPadDelegate, TVTouchpadDelegate, TVSettingsDelegate, UIAlertViewDelegate>

@end
