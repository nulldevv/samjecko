#import <UIKit/UIKit.h>

@interface AUQRHelper : NSObject

+ (UIImage *)imageForString:(NSString *)string;
+ (UIImage *)imageForString:(NSString *)string targetSize:(CGFloat)targetSize;

@end
