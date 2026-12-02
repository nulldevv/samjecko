#import <UIKit/UIKit.h>
#import "IMAudioEngine.h"
#import "IMAudioStreamer.h"
#import "IMSettingsViewController.h"

@interface IMMainViewController : UIViewController <IMAudioEngineDelegate, IMAudioStreamerDelegate, IMSettingsDelegate>

@end
