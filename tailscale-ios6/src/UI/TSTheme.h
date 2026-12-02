#import <UIKit/UIKit.h>

@interface TSTheme : NSObject

+ (instancetype)shared;

@property (nonatomic, readonly) BOOL isDark;
- (void)setDark:(BOOL)dark;

// Colors
- (UIColor *)backgroundColor;
- (UIColor *)tableBackgroundColor;
- (UIColor *)cellBackgroundColor;
- (UIColor *)primaryTextColor;
- (UIColor *)secondaryTextColor;
- (UIColor *)separatorColor;
- (UIColor *)accentColor;
- (UIColor *)onlineGreenColor;
- (UIColor *)offlineGreyColor;
- (UIColor *)exitNodeBlueColor;
- (UIColor *)sshPurpleColor;
- (UIColor *)subnetOrangeColor;

// Dynamic Graphics
- (UIImage *)pillImageWithColor:(UIColor *)color text:(NSString *)text font:(UIFont *)font;
- (UIImage *)osIconForOS:(NSString *)os isOnline:(BOOL)isOnline size:(CGSize)size;
- (UIImage *)glossyButtonImageWithColor:(UIColor *)color highlighted:(BOOL)highlighted;
- (UIImage *)navigationBarBackgroundImage;

@end
