#import <UIKit/UIKit.h>
#pragma clang diagnostic ignored "-Wunguarded-availability"
void STRequestNotifications(void)
{
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 80000
    UIApplication *app = [UIApplication sharedApplication];
    if ([app respondsToSelector:@selector(registerUserNotificationSettings:)])
        [app registerUserNotificationSettings:[UIUserNotificationSettings
                                                  settingsForTypes:UIUserNotificationTypeAlert |
                                                                   UIUserNotificationTypeSound |
                                                                   UIUserNotificationTypeBadge
                                                        categories:nil]];
#endif
}
