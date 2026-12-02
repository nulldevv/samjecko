#import <UIKit/UIKit.h>

@interface RDIcons : NSObject

+ (UIImage *)tabListIcon;
+ (UIImage *)tabFeedIcon;
+ (UIImage *)tabAccountIcon;

+ (UIImage *)upvoteIcon:(CGSize)size active:(BOOL)active;
+ (UIImage *)downvoteIcon:(CGSize)size active:(BOOL)active;
+ (UIImage *)starIcon:(CGSize)size saved:(BOOL)saved;

@end
