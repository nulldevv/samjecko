#import <UIKit/UIKit.h>

@interface DLIcons : NSObject

// 30x30 Tab Bar Icons
+ (UIImage *)coursesTabIcon;
+ (UIImage *)wordsTabIcon;
+ (UIImage *)profileTabIcon;
+ (UIImage *)settingsTabIcon;

// Skill Topic Vector Icon (32x32)
+ (UIImage *)skillIconForTitle:(NSString *)title index:(NSInteger)index;

// Header, Badge & Lesson Vector Icons
+ (UIImage *)flameIcon:(CGSize)size;
+ (UIImage *)gemIcon:(CGSize)size;
+ (UIImage *)heartIcon:(CGSize)size;
+ (UIImage *)crownIcon:(CGSize)size;
+ (UIImage *)boltIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)speakerIcon:(CGSize)size color:(UIColor *)color;
+ (UIImage *)mascotIcon:(CGSize)size;
+ (UIImage *)flagIconForCourseId:(NSString *)courseId size:(CGSize)size;

// iOS 6 Aqua Skeuomorphic Styling Helpers
+ (UIColor *)aquaNavigationBarTintColor;
+ (UIColor *)aquaPinstripeBackgroundColor;
+ (void)styleAquaNavigationBar:(UINavigationBar *)navBar;
+ (void)styleAquaButton:(UIButton *)btn baseColor:(UIColor *)color;

@end
