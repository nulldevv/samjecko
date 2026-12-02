#import <UIKit/UIKit.h>

@interface LXIcons : NSObject

+ (UIImage *)backIcon;
+ (UIImage *)forwardIcon;
+ (UIImage *)reloadIcon;
+ (UIImage *)stopIcon;
+ (UIImage *)bookmarksIcon;
+ (UIImage *)tabsIconWithCount:(NSUInteger)count;
+ (UIImage *)linksListIcon;
+ (UIImage *)actionIcon;
+ (UIImage *)settingsIcon;
+ (UIImage *)readerIconActive:(BOOL)active;

@end
