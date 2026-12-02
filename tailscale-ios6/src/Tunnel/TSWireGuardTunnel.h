#import <Foundation/Foundation.h>
#import "TSUTunDevice.h"

@interface TSWireGuardPeer : NSObject {
@public
    uint8_t sharedKey[32];
}
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *publicKeyBase64;
@property (nonatomic, strong) NSArray *allowedIPs;
@property (nonatomic, copy) NSString *endpointHost;
@property (nonatomic) int endpointPort;
@property (nonatomic) uint64_t txCounter;
@property (nonatomic) uint64_t rxCounter;
@property (nonatomic) BOOL hasSharedKey;
@end

@interface TSWireGuardTunnel : NSObject

@property (nonatomic, readonly) BOOL isRunning;
@property (nonatomic, readonly) unsigned long long bytesSent;
@property (nonatomic, readonly) unsigned long long bytesReceived;
@property (nonatomic, readonly) uint32_t packetsSent;
@property (nonatomic, readonly) uint32_t packetsReceived;

- (BOOL)startWithUTun:(TSUTunDevice *)utun
           privateKey:(const uint8_t *)privateKey
                peers:(NSArray *)peers
                error:(NSError **)error;

- (void)stop;

@end
