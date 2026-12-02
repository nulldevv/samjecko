#import <UIKit/UIKit.h>

@interface OGGoogleAuthViewController : UIViewController

@property (nonatomic) NSInteger initialMode; // 0 = Handoff/QR, 1 = In-App Web, 2 = Device Code

@end
