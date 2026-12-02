#import "BaseModule.h"

@interface BatteryModule : BaseModule
@property (nonatomic, assign, readonly) float batteryLevel;
@property (nonatomic, assign, readonly) int batteryState;
@property (nonatomic, assign, readonly) BOOL isLowPowerModeEnabled;
- (void)startMonitoring;
- (void)stopMonitoring;
- (void)setLowPowerModeEnabled:(BOOL)enabled;
@end