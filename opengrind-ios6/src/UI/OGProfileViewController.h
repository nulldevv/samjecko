#import <UIKit/UIKit.h>
#import "OGModels.h"

@interface OGProfileViewController : UIViewController

@property (nonatomic, strong) OGProfile *profile;
@property (nonatomic) long long profileId;
@property (nonatomic, strong) NSArray *profileList;
@property (nonatomic) NSInteger currentIndex;

@end
