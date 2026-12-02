#import <Foundation/Foundation.h>

@protocol IMAudioStreamerDelegate <NSObject>
@optional
- (void)audioStreamerDidConnect;
- (void)audioStreamerDidFailWithError:(NSString *)error;
- (void)audioStreamerDidUpdateStatsPackets:(NSUInteger)packets bytes:(NSUInteger)bytes;
@end

@interface IMAudioStreamer : NSObject

@property (nonatomic, weak) id<IMAudioStreamerDelegate> delegate;
@property (nonatomic, readonly) BOOL isStreaming;
@property (nonatomic, readonly) NSUInteger packetsSent;
@property (nonatomic, readonly) NSUInteger bytesSent;
@property (nonatomic, assign) NSUInteger sampleRate;
@property (nonatomic, copy) NSString *protocolMode;

+ (NSString *)localWiFiIPAddress;
- (BOOL)startStreamingToHost:(NSString *)host port:(NSUInteger)port protocol:(NSString *)protocol sampleRate:(NSUInteger)sampleRate error:(NSString **)error;
- (BOOL)startStreamingToHost:(NSString *)host port:(NSUInteger)port useTCP:(BOOL)useTCP error:(NSString **)error;
- (void)sendAudioData:(const void *)bytes length:(NSUInteger)length;
- (void)stopStreaming;
- (void)resetStats;

@end
