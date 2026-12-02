#import <Foundation/Foundation.h>
#import "TVCommon.h"

@protocol TVClientDelegate <NSObject>
@optional
- (void)tvClientDidSendKey:(TVKeyCode)keyCode;
- (void)tvClientDiscoveredDevicesUpdated:(NSArray *)devices;
@end

@interface TVClient : NSObject <NSNetServiceBrowserDelegate, NSNetServiceDelegate>

@property (nonatomic, weak) id<TVClientDelegate> delegate;
@property (nonatomic, copy) NSString *deviceName;
@property (nonatomic, copy) NSString *host;
@property (nonatomic, assign) NSInteger port;
@property (nonatomic, copy) NSString *protocol; // @"AppleTV", @"Roku", @"Android", @"HTTP"
@property (nonatomic, strong, readonly) NSMutableArray *discoveredDevices;

+ (instancetype)sharedClient;

- (void)startDiscovery;
- (void)stopDiscovery;
- (void)sendKeyCode:(TVKeyCode)keyCode;
- (void)sendText:(NSString *)text;
- (void)sendMouseClick;
- (void)sendMouseMoveX:(int)dx y:(int)dy;
- (void)selectDevice:(TVDiscoveredDevice *)device;
- (void)pingActiveHostWithCompletion:(void (^)(BOOL isOnline))completion;
- (BOOL)executeAdbShellCommand:(NSString *)shellCmd onHost:(NSString *)host port:(NSInteger)port;

@end
