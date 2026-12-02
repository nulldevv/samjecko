#import <UIKit/UIKit.h>
#import "LXSettings.h"

@interface LXThemeManager : NSObject

+ (instancetype)sharedManager;

+ (UIColor *)navBarTintColor;
+ (UIColor *)toolBarTintColor;
+ (UIColor *)addressBarBackgroundColor;
+ (UIColor *)addressBarBorderColor;
+ (UIColor *)gsmBadgeBackgroundColor;
+ (UIColor *)gsmBadgeTextColor;

+ (void)applyGlobalAppearance;

@end
