#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface PCTheme : NSObject

+ (UIColor *)primaryBlue;
+ (UIColor *)darkNavy;
+ (UIColor *)bannerBackground;
+ (UIColor *)badgeColorForMethod:(NSString *)method;
+ (UIColor *)badgeColorForStatus:(NSInteger)status error:(NSString *)error;

+ (UIImage *)navigationBarBackgroundImage;
+ (UIImage *)glossyButtonWithColor:(UIColor *)tint height:(CGFloat)height cornerRadius:(CGFloat)radius;
+ (void)applyNavigationTheme:(UINavigationBar *)bar;

+ (UIImage *)tabIconTraffic;
+ (UIImage *)tabIconApps;
+ (UIImage *)tabIconComposer;
+ (UIImage *)tabIconSettings;

@end
