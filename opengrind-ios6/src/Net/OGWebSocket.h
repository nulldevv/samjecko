#import <Foundation/Foundation.h>

@class OGWebSocket;

@protocol OGWebSocketDelegate <NSObject>
- (void)webSocketDidOpen:(OGWebSocket *)socket;
- (void)webSocket:(OGWebSocket *)socket didReceiveText:(NSString *)text;
- (void)webSocket:(OGWebSocket *)socket didReceiveData:(NSData *)data;
- (void)webSocket:(OGWebSocket *)socket didCloseWithReason:(NSString *)reason;
@end

// RFC 6455 WebSocket client over TNTLSSocket (TLS 1.2/1.3) with ordered HTTP/1.1 Upgrade headers.
@interface OGWebSocket : NSObject

- (instancetype)initWithURL:(NSURL *)url
         orderedHeaderPairs:(NSArray *)orderedHeaderPairs
               offerDeflate:(BOOL)offerDeflate
                   delegate:(id<OGWebSocketDelegate>)delegate;

@property (nonatomic, readonly) BOOL isOpen;
@property (nonatomic, readonly) BOOL serverNegotiatedDeflate;
@property (nonatomic, readonly, copy) NSString *connectedHost;

- (void)open;
- (BOOL)sendText:(NSString *)text;
- (BOOL)sendData:(NSData *)data;
- (BOOL)sendPing;
- (void)close;

@end
