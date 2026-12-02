#import <UIKit/UIKit.h>

@interface IMIcons : NSObject

+ (UIImage *)micIcon:(CGSize)size muted:(BOOL)muted color:(UIColor *)color;
+ (UIImage *)settingsIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)broadcastIcon:(CGSize)size color:(UIColor *)color;

@end
