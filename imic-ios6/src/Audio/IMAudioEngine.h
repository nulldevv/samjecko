#import <Foundation/Foundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>

@protocol IMAudioEngineDelegate <NSObject>
@optional
- (void)audioEngineDidProduceAudioBytes:(const void *)bytes length:(NSUInteger)length;
- (void)audioEngineDidUpdateLevel:(float)level peakLevel:(float)peakLevel;
- (void)audioEngineDidFailWithError:(NSString *)error;
@end

@interface IMAudioEngine : NSObject

@property (nonatomic, weak) id<IMAudioEngineDelegate> delegate;
@property (nonatomic, readonly) BOOL isRecording;
@property (nonatomic, assign) BOOL isMuted;
@property (nonatomic, assign) Float64 sampleRate;
@property (nonatomic, assign) UInt32 bufferByteSize;

- (instancetype)initWithSampleRate:(Float64)sampleRate bufferByteSize:(UInt32)bufferByteSize;
- (BOOL)startRecording:(NSString **)error;
- (void)stopRecording;

@end
