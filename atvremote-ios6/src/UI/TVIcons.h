#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, TVArrowDirection) {
    TVArrowDirectionUp = 0,
    TVArrowDirectionDown,
    TVArrowDirectionLeft,
    TVArrowDirectionRight
};

@interface TVIcons : NSObject

+ (UIImage *)powerIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)backIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)homeIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)menuIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)arrowIcon:(TVArrowDirection)dir size:(CGSize)size color:(UIColor *)color;
+ (UIImage *)rewindIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)playPauseIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)fastForwardIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)volumeDownIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)volumeMuteIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)volumeUpIcon:(CGSize)size color:(UIColor *)color;

@end
