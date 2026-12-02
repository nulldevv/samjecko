#import "BaseModule.h"

@interface FlashlightModule : BaseModule
@property (nonatomic, assign, readonly) BOOL torchActive;
- (void)toggleTorch;
@end