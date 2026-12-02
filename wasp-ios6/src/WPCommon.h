// WPCommon.h - Shared macros, constants and notifications for Wasp iOS 6.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#pragma clang diagnostic error "-Wunguarded-availability"

#define L(key) NSLocalizedString((key), nil)
#define WPIsPad() (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad)
#define WPLog(fmt, ...) NSLog((@"[Wasp] " fmt), ##__VA_ARGS__)

static inline void WPMain(dispatch_block_t block)
{
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

// Notifications
extern NSString * const WPConnectionStateDidChangeNotification;
extern NSString * const WPPlayerStatusDidChangeNotification;
extern NSString * const WPTrackDidChangeNotification;
extern NSString * const WPCoverArtDidChangeNotification;
extern NSString * const WPLyricsDidChangeNotification;
extern NSString * const WPQueueDidChangeNotification;
extern NSString * const WPPlaylistsDidChangeNotification;
extern NSString * const WPDiscoveredServersDidChangeNotification;

// Error Domain
extern NSString * const WPErrorDomain;

extern NSString * const WPSideBySideArtworkPreference;

enum {
    WPErrorNetwork        = -1,
    WPErrorTimeout        = -2,
    WPErrorBadResponse    = -3,
    WPErrorDisconnected   = -4,
    WPErrorHandshake      = -5,
};

NSError *WPMakeError(NSInteger code, NSString *message);

// Accept only JSON scalar values before sending string or numeric messages.
static inline NSString *WPJSONText(id value) {
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value isKindOfClass:[NSNumber class]]) return [value stringValue];
    return nil;
}
