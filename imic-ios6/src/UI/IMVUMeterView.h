#import <UIKit/UIKit.h>

@interface IMVUMeterView : UIView

@property (nonatomic, assign) float level; // 0.0 to 1.0
@property (nonatomic, assign) float peakLevel; // 0.0 to 1.0
@property (nonatomic, assign) BOOL isMuted;

- (void)reset;

@end
