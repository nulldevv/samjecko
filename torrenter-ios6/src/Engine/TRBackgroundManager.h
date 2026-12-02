#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import "TRTorrent.h"

@interface TRBackgroundManager : NSObject

+ (instancetype)sharedManager;

- (void)startBackgroundKeepalive;
- (void)stopBackgroundKeepalive;

- (void)postCompletionNotificationForTorrent:(TRTorrent *)torrent;

@end
