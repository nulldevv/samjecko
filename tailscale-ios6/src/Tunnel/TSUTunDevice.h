#import <Foundation/Foundation.h>

@interface TSUTunDevice : NSObject

@property (nonatomic, readonly) int fd;
@property (nonatomic, readonly) NSString *interfaceName;
@property (nonatomic, readonly) NSString *assignedIP;
@property (nonatomic, readonly) BOOL isUp;

- (BOOL)openTunnelWithIP:(NSString *)ip error:(NSError **)error;
- (NSString *)helperPath;
- (BOOL)setRoutesForSubnets:(NSArray *)subnets isExitNode:(BOOL)isExitNode error:(NSError **)error;
- (void)teardown;

- (ssize_t)readIPPacket:(uint8_t *)buffer maxLength:(size_t)maxLength;
- (ssize_t)writeIPPacket:(const uint8_t *)packet length:(size_t)length isIPv6:(BOOL)isIPv6;

@end
