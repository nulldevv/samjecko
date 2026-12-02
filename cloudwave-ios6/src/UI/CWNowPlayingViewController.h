#import <UIKit/UIKit.h>
#import "CWPlayerManager.h"

@interface CWNowPlayingViewController : UIViewController <CWPlayerDelegate>

@property (nonatomic, strong) CWTrack *track;

@end
