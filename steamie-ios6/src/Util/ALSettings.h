#import <Foundation/Foundation.h>
@interface ALSettings : NSObject
+ (void)registerDefaults;
+ (void)save;
+ (BOOL)darkTheme;
+ (void)setDarkTheme:(BOOL)value;
@end
