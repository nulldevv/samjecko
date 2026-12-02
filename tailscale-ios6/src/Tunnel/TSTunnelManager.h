#import <Foundation/Foundation.h>
#import "TSNode.h"

typedef NS_ENUM(NSInteger, TSTunnelState) {
    TSTunnelStateDisconnected = 0,
    TSTunnelStateConnecting   = 1,
    TSTunnelStateConnected    = 2,
    TSTunnelStateError        = 3,
};

extern NSString * const TSTunnelStateDidChangeNotification;
extern NSString * const TSTunnelStatsDidUpdateNotification;

@interface TSTunnelManager : NSObject

@property (nonatomic, readonly) TSTunnelState state;
@property (nonatomic, readonly) NSString *statusMessage;
@property (nonatomic, readonly) NSString *assignedIP;
@property (nonatomic, readonly) NSString *interfaceName;
@property (nonatomic, readonly) unsigned long long bytesIn;
@property (nonatomic, readonly) unsigned long long bytesOut;
@property (nonatomic, readonly) uint32_t packetsIn;
@property (nonatomic, readonly) uint32_t packetsOut;

+ (instancetype)shared;

- (void)connectWithCompletion:(void (^)(BOOL success, NSError *error))completion;
- (void)disconnect;

- (NSString *)publicKeyBase64;

@end
