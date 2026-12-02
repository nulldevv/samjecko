// PCCommon.h - Shared macros, constants and iOS 5.0+ safe utilities for PCAPiOS.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "PCFoundationCompatibility.h"
#import "PCEarlierUI.h"
#import "RetroUIKit.h"

// Any API newer than the iOS 5.0 deployment target is a hard error in files that include this header.
#pragma clang diagnostic error "-Wunguarded-availability"

#define PCVersion @"1.0.3"
#define L(key) NSLocalizedString((key), nil)
#define PCIsPad() (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad)
#define PCLog(fmt, ...) NSLog((@"[PCAPiOS] " fmt), ##__VA_ARGS__)

static inline void PCMain(dispatch_block_t block)
{
    if ([NSThread isMainThread]) block();
    else dispatch_async(dispatch_get_main_queue(), block);
}

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability"
static inline NSTextAlignment PCTextAlignmentCenter(void)
{
    return (NSTextAlignment)1;
}
static inline NSTextAlignment PCTextAlignmentRight(void)
{
    return (NSTextAlignment)2;
}
static inline NSLineBreakMode PCLineBreakTail(void)
{
    return (NSLineBreakMode)4;
}
static inline NSLineBreakMode PCLineBreakHead(void)
{
    return (NSLineBreakMode)3;
}
static inline NSLineBreakMode PCLineBreakMiddle(void)
{
    return (NSLineBreakMode)5;
}
#pragma clang diagnostic pop

extern NSString * const PCErrorDomain;
extern NSString * const PCCaptureStoreDidChangeNotification;
extern NSString * const PCCaptureStateDidChangeNotification;
extern NSString * const PCSettingsDidChangeNotification;
extern NSString * const PCOpenRequestInComposerNotification;

enum {
    PCErrorNetwork       = -1,
    PCErrorTLS           = -2,
    PCErrorCertificate   = -3,
    PCErrorTimeout       = -4,
    PCErrorCancelled     = -5,
    PCErrorBadResponse   = -6,
};

NSError *PCMakeError(NSInteger code, NSString *message);

NSString *PCStr(id value);
NSDictionary *PCDict(id value);
NSArray *PCArr(id value);
NSInteger PCInt(id value);
BOOL PCBool(id value);

NSString *PCSpoolDirectory(void);
NSString *PCSpoolEventsFilePath(void);
NSString *PCSpoolConfigFilePath(void);
NSString *PCFormatBytes(long long bytes);
NSString *PCDeviceLANAddress(void);
