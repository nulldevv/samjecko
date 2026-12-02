#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "TRLegacyCompatibility.h"
#import "TRModern.h"

#pragma clang diagnostic error "-Wunguarded-availability"

#define L(key) NSLocalizedString((key), nil)
#define TRIsPad() (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad)
#define TRLog(fmt, ...) NSLog((@"[Torrenter] " fmt), ##__VA_ARGS__)

static inline void TRMain(dispatch_block_t block)
{
    if ([NSThread isMainThread]) block();
    else dispatch_async(dispatch_get_main_queue(), block);
}

static inline uint32_t TRReadBigUInt32(const void *ptr) {
    uint32_t val;
    memcpy(&val, ptr, sizeof(val));
    return OSSwapBigToHostInt32(val);
}

static inline uint64_t TRReadBigUInt64(const void *ptr) {
    uint64_t val;
    memcpy(&val, ptr, sizeof(val));
    return OSSwapBigToHostInt64(val);
}

static inline uint16_t TRReadBigUInt16(const void *ptr) {
    uint16_t val;
    memcpy(&val, ptr, sizeof(val));
    return OSSwapBigToHostInt16(val);
}

extern NSString * const TRErrorDomain;
extern NSString * const TRThemeDidChangeNotification;
extern NSString * const TRSettingsDidChangeNotification;
extern NSString * const TRTorrentsUpdatedNotification;
extern NSString * const TRTorrentStatusDidChangeNotification;

enum {
    TRErrorNetwork        = -1,
    TRErrorTLS            = -2,
    TRErrorCertificate    = -3,
    TRErrorTimeout        = -4,
    TRErrorBencode        = -5,
    TRErrorInvalidTorrent = -6,
    TRErrorDiskIO         = -7,
    TRErrorPieceHash      = -8,
    TRErrorTracker        = -9,
    TRErrorCancelled      = -10,
    TRErrorNotFound       = -11
};
#define TRErrorBadResponse TRErrorInvalidTorrent

NSError *TRMakeError(NSInteger code, NSString *message);
NSString *TRAppVersion(void);

uint64_t TRMonotonicMicros(void);
NSString *TRFormatBytes(unsigned long long bytes);
NSString *TRFormatSpeed(double bytesPerSec);
NSString *TRFormatETA(NSTimeInterval seconds);
NSString *TRFormatRatio(double ratio);
NSString *TRHexString(NSData *data);
NSData *TRDataFromHex(NSString *hex);
NSData *TRSHA1(NSData *data);
void TRSHA1Raw(const void *bytes, size_t length, unsigned char out20[20]);
NSString *TRPeerIdGenerate(void);
