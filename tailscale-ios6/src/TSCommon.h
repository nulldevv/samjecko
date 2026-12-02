#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "TSLegacyCompatibility.h"
#import "TSModern.h"

#pragma clang diagnostic error "-Wunguarded-availability"

#define L(key) NSLocalizedString((key), nil)
#define TSIsPad() (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad)
#define TSLog(fmt, ...) NSLog((@"[Tailscale] " fmt), ##__VA_ARGS__)

static inline void TSMain(dispatch_block_t block)
{
    if ([NSThread isMainThread]) block();
    else dispatch_async(dispatch_get_main_queue(), block);
}

extern NSString * const TSErrorDomain;
extern NSString * const TSThemeDidChangeNotification;
extern NSString * const TSSettingsDidChangeNotification;
extern NSString * const TSNodesDidUpdateNotification;
extern NSString * const TSAccountDidChangeNotification;

enum {
    TSErrorNetwork         = -1,
    TSErrorTLS             = -2,
    TSErrorCertificate     = -3,
    TSErrorAuth            = -4,
    TSErrorTimeout         = -5,
    TSErrorNotFound        = -6,
    TSErrorInvalidResponse = -7,
    TSErrorCancelled       = -8,
    TSErrorUnsupported     = -9,
};
#define TSErrorBadResponse TSErrorInvalidResponse

NSError *TSMakeError(NSInteger code, NSString *message);
NSString *TSAppVersion(void);

uint64_t TSMonotonicMicros(void);
NSString *TSFormatBytes(unsigned long long bytes);
NSString *TSFormatRelativeDate(NSDate *date);
NSString *TSHexString(NSData *data);
NSData *TSDataFromHex(NSString *hex);
