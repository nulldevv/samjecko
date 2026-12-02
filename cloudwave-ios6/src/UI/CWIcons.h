#import <UIKit/UIKit.h>

@interface CWIcons : NSObject

// 30x30 Tab Bar Icons
+ (UIImage *)discoverTabIcon;
+ (UIImage *)libraryTabIcon;
+ (UIImage *)profileTabIcon;

// Transport & UI Vector Icons
+ (UIImage *)playIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)pauseIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)prevIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)nextIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)heartIconFilled:(BOOL)filled size:(CGSize)size color:(UIColor *)color;
+ (UIImage *)placeholderArtwork:(CGSize)size;

@end
