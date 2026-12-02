#import <UIKit/UIKit.h>

@interface OGQRGenerator : NSObject

+ (UIImage *)qrImageForString:(NSString *)string size:(CGFloat)pixelSize;

@end
