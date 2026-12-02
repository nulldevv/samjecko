#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#define AU_APP_NAME @"Authenticator"
#define AU_APP_VERSION @"1.0.0"

extern NSString *const AUThemeDidChangeNotification;

#pragma clang diagnostic ignored "-Wdeprecated-declarations"

void AULog(NSString *format, ...);
