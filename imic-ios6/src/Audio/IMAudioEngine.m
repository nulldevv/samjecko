#import "IMAudioEngine.h"

#define IM_NUM_BUFFERS 3

@interface IMAudioEngine () {
    AudioQueueRef _audioQueue;
    AudioQueueBufferRef _buffers[IM_NUM_BUFFERS];
    AudioStreamBasicDescription _format;
}
@property (nonatomic, assign) BOOL isRecording;
@end

static void IMAudioInputCallback(void *inUserData,
                                 AudioQueueRef inAQ,
                                 AudioQueueBufferRef inBuffer,
                                 const AudioTimeStamp *inStartTime,
                                 UInt32 inNumberPacketDescriptions,
                                 const AudioStreamPacketDescription *inPacketDescs) {
    IMAudioEngine *engine = (__bridge IMAudioEngine *)inUserData;
    if (!engine.isRecording) return;
    
    UInt32 byteSize = inBuffer->mAudioDataByteSize;
    if (byteSize > 0) {
        const int16_t *samples = (const int16_t *)inBuffer->mAudioData;
        NSUInteger sampleCount = byteSize / sizeof(int16_t);
        
        // Calculate peak and RMS level for VU meter
        int32_t peak = 0;
        int64_t sumSquares = 0;
        for (NSUInteger i = 0; i < sampleCount; i++) {
            int16_t sample = samples[i];
            int32_t absSample = (sample < 0) ? -sample : sample;
            if (absSample > peak) peak = absSample;
            sumSquares += (int64_t)sample * sample;
        }
        
        float peakLevel = (float)peak / 32768.0f;
        float rms = sqrtf((float)sumSquares / (float)sampleCount) / 32768.0f;
        if (peakLevel > 1.0f) peakLevel = 1.0f;
        if (rms > 1.0f) rms = 1.0f;
        
        // Send level to delegate
        dispatch_async(dispatch_get_main_queue(), ^{
            if ([engine.delegate respondsToSelector:@selector(audioEngineDidUpdateLevel:peakLevel:)]) {
                [engine.delegate audioEngineDidUpdateLevel:rms peakLevel:peakLevel];
            }
        });
        
        // Pass data if not muted
        if (!engine.isMuted) {
            if ([engine.delegate respondsToSelector:@selector(audioEngineDidProduceAudioBytes:length:)]) {
                [engine.delegate audioEngineDidProduceAudioBytes:inBuffer->mAudioData length:byteSize];
            }
        }
    }
    
    // Re-enqueue buffer
    if (engine.isRecording) {
        AudioQueueEnqueueBuffer(inAQ, inBuffer, 0, NULL);
    }
}

@implementation IMAudioEngine

- (instancetype)initWithSampleRate:(Float64)sampleRate bufferByteSize:(UInt32)bufferByteSize {
    self = [super init];
    if (self) {
        _sampleRate = (sampleRate > 0) ? sampleRate : 16000.0;
        _bufferByteSize = (bufferByteSize > 0) ? bufferByteSize : 1024;
        _isRecording = NO;
        _isMuted = NO;
        _audioQueue = NULL;
    }
    return self;
}

- (void)dealloc {
    [self stopRecording];
}

- (BOOL)startRecording:(NSString **)error {
    [self stopRecording];
    
    // Setup Audio Session for recording
    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *sessErr = nil;
    if ([session respondsToSelector:@selector(setCategory:error:)]) {
        [session setCategory:AVAudioSessionCategoryPlayAndRecord error:&sessErr];
    }
    if ([session respondsToSelector:@selector(setActive:error:)]) {
        [session setActive:YES error:&sessErr];
    }
    
    memset(&_format, 0, sizeof(_format));
    _format.mSampleRate = _sampleRate;
    _format.mFormatID = kAudioFormatLinearPCM;
    _format.mFormatFlags = kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked;
    _format.mBitsPerChannel = 16;
    _format.mChannelsPerFrame = 1;
    _format.mBytesPerFrame = 2;
    _format.mFramesPerPacket = 1;
    _format.mBytesPerPacket = 2;
    
    OSStatus status = AudioQueueNewInput(&_format,
                                         IMAudioInputCallback,
                                         (__bridge void *)self,
                                         NULL,
                                         kCFRunLoopCommonModes,
                                         0,
                                         &_audioQueue);
    if (status != noErr) {
        if (error) *error = [NSString stringWithFormat:@"AudioQueueNewInput failed: %d", (int)status];
        return NO;
    }
    
    // Allocate and enqueue buffers
    for (int i = 0; i < IM_NUM_BUFFERS; i++) {
        status = AudioQueueAllocateBuffer(_audioQueue, _bufferByteSize, &_buffers[i]);
        if (status != noErr) {
            if (error) *error = [NSString stringWithFormat:@"AudioQueueAllocateBuffer failed: %d", (int)status];
            [self stopRecording];
            return NO;
        }
        status = AudioQueueEnqueueBuffer(_audioQueue, _buffers[i], 0, NULL);
    }
    
    self.isRecording = YES;
    status = AudioQueueStart(_audioQueue, NULL);
    if (status != noErr) {
        if (error) *error = [NSString stringWithFormat:@"AudioQueueStart failed: %d", (int)status];
        [self stopRecording];
        return NO;
    }
    
    return YES;
}

- (void)stopRecording {
    if (_isRecording) {
        self.isRecording = NO;
        if (_audioQueue) {
            AudioQueueStop(_audioQueue, true);
            for (int i = 0; i < IM_NUM_BUFFERS; i++) {
                if (_buffers[i]) {
                    AudioQueueFreeBuffer(_audioQueue, _buffers[i]);
                    _buffers[i] = NULL;
                }
            }
            AudioQueueDispose(_audioQueue, true);
            _audioQueue = NULL;
        }
    }
}

@end
