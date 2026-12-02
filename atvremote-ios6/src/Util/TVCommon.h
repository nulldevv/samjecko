#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#define TV_PREF_HOST @"TV_Host"
#define TV_PREF_PORT @"TV_Port"
#define TV_PREF_PROTO @"TV_Proto"
#define TV_PREF_DEVICE_NAME @"TV_Device_Name"
#define TV_DEFAULT_HOST @"192.168.1.100"
#define TV_DEFAULT_PORT 5555
#define TV_DEFAULT_PROTO @"Android"

typedef NS_ENUM(NSInteger, TVKeyCode) {
    TVKeyCodeUp = 19,
    TVKeyCodeDown = 20,
    TVKeyCodeLeft = 21,
    TVKeyCodeRight = 22,
    TVKeyCodeCenter = 23,
    TVKeyCodeBack = 4,
    TVKeyCodeHome = 3,
    TVKeyCodeMenu = 82,
    TVKeyCodeVolumeUp = 24,
    TVKeyCodeVolumeDown = 25,
    TVKeyCodeMute = 164,
    TVKeyCodePlayPause = 85,
    TVKeyCodePower = 26,
    TVKeyCodeRewind = 89,
    TVKeyCodeFastForward = 90
};

@interface TVDiscoveredDevice : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *host;
@property (nonatomic, assign) NSInteger port;
@property (nonatomic, copy) NSString *protocol;
@end

#define TVLocalizedString(key) [[NSBundle mainBundle] localizedStringForKey:(key) value:@"" table:nil]
