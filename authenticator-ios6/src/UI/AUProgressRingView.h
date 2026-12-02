#import <UIKit/UIKit.h>

@interface AUProgressRingView : UIView

@property (nonatomic, assign) CGFloat progress; // 1.0 (full) down to 0.0 (empty)
@property (nonatomic, assign) NSUInteger remainingSeconds;
@property (nonatomic, assign) BOOL showSecondsText;
@property (nonatomic, assign) CGFloat ringWidth;

- (void)setProgress:(CGFloat)progress remainingSeconds:(NSUInteger)seconds animated:(BOOL)animated;

@end
