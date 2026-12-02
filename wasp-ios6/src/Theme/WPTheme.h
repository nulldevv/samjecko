// WPTheme.h - Skeuomorphic iOS 6 theme and procedural graphics for Wasp.
#import <UIKit/UIKit.h>

@interface WPTheme : NSObject

// Palette
+ (UIColor *)amberColor;
+ (UIColor *)amberLightColor;
+ (UIColor *)amberDarkColor;
+ (UIColor *)charcoalColor;
+ (UIColor *)cardBackgroundColor;
+ (UIColor *)textPrimaryColor;
+ (UIColor *)textSecondaryColor;
+ (UIColor *)separatorColor;

// Procedural iOS 6 UI Assets
+ (UIImage *)navigationBarBackgroundImage;
+ (UIImage *)tabBarBackgroundImage;
+ (UIImage *)texturedBackgroundImageWithSize:(CGSize)size;
+ (UIImage *)glossyButtonWithColor:(UIColor *)tint height:(CGFloat)height cornerRadius:(CGFloat)radius;
+ (UIImage *)metallicSliderThumb;
+ (UIImage *)sliderTrackMinimum;
+ (UIImage *)sliderTrackMaximum;
+ (UIImage *)starImageFilled:(BOOL)filled;
+ (UIImage *)playbackButtonWithSymbol:(NSString *)symbol size:(CGSize)size highlighted:(BOOL)highlighted;

// View styling helpers
+ (void)applySkeuomorphicShadowToView:(UIView *)view;
+ (void)applyAlbumArtFrameToView:(UIView *)view;

@end
