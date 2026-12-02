// WPBsdSocket.h - Asynchronous line-buffered TCP socket for iOS 6.
#import <Foundation/Foundation.h>

@class WPBsdSocket;

@protocol WPBsdSocketDelegate <NSObject>
@optional
- (void)socketDidConnect:(WPBsdSocket *)sock;
- (void)socket:(WPBsdSocket *)sock didReceiveLine:(NSString *)line;
- (void)socket:(WPBsdSocket *)sock didDisconnectWithError:(NSError *)error;
@end

@interface WPBsdSocket : NSObject <NSStreamDelegate>

@property (nonatomic, weak) id<WPBsdSocketDelegate> delegate;
@property (nonatomic, readonly) BOOL isConnected;
@property (nonatomic, readonly) BOOL isConnecting;
@property (nonatomic, readonly) NSString *connectedHost;
@property (nonatomic, readonly) NSInteger connectedPort;

- (void)connectToHost:(NSString *)host port:(NSInteger)port timeout:(NSTimeInterval)timeout;
- (void)disconnect;
- (void)sendLine:(NSString *)line;
- (void)sendData:(NSData *)data;

@end
