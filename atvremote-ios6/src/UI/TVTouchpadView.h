#import <UIKit/UIKit.h>

@protocol TVTouchpadDelegate <NSObject>
- (void)touchpadDidTap;
- (void)touchpadDidPanDeltaX:(CGFloat)dx deltaY:(CGFloat)dy;
@end

@interface TVTouchpadView : UIView

@property (nonatomic, weak) id<TVTouchpadDelegate> delegate;

@end
