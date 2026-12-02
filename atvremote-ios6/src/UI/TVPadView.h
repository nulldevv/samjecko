#import <UIKit/UIKit.h>
#import "TVCommon.h"

@protocol TVPadDelegate <NSObject>
- (void)tvPadDidPressKey:(TVKeyCode)key;
@end

@interface TVPadView : UIView

@property (nonatomic, weak) id<TVPadDelegate> delegate;

@end
