#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "TNEarlierUI.h"
#import "TNFoundationCompatibility.h"

#define L(key) NSLocalizedString((key), nil)
#define LXIsPad() (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad)
#define LXLog(fmt, ...) NSLog((@"[Lynxie] " fmt), ##__VA_ARGS__)

static inline void LXMain(dispatch_block_t block)
{
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

extern NSString * const LXSettingsDidChangeNotification;
extern NSString * const LXBookmarksDidChangeNotification;
extern NSString * const LXHistoryDidChangeNotification;
extern NSString * const LXOfflinePagesDidChangeNotification;

NSString *LXFormatBytes(NSUInteger bytes);
NSString *LXFormatDuration(NSTimeInterval seconds);
NSString *LXDocumentsDirectory(void);
NSString *LXOfflineDirectory(void);
