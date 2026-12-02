#import "SHRegressionTests.h"
#import "SHCommon.h"
#import "SHInstagram.h"
#import "SHThreadViewController.h"
#import "SHUtils.h"
#import <AVFoundation/AVFoundation.h>

@interface SHThreadViewController (SHVoiceRegressionSelectors)
- (void)playVoice:(SHDirectMessage *)message;
- (void)stopVoice;
@end
static SHThreadViewController *SHTestVoiceController;
static NSUInteger SHVoiceTestGeneration;
static void SHVoiceResult(NSDictionary *report) {
    [[SHUtils JSONDataFromObject:report] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"voice-integration.json"] atomically:YES];
}
static void SHVoiceTick(NSUInteger generation,NSUInteger count) {
    if(generation!=SHVoiceTestGeneration)return;
    AVPlayer *player=[SHTestVoiceController valueForKey:@"voicePlayer"];
    NSTimeInterval seconds=player?CMTimeGetSeconds(player.currentTime):0;
    if((player.currentItem.status==AVPlayerItemStatusReadyToPlay && seconds>0.15) || count>=200) {
        NSString *local=[SHTestVoiceController valueForKey:@"voiceLocalPath"];
        BOOL converted=local.length && [[NSFileManager defaultManager] fileExistsAtPath:local];
        BOOL passed=player.currentItem.status==AVPlayerItemStatusReadyToPlay && seconds>0.15;
        float rate=player.rate;
        [SHTestVoiceController stopVoice];SHTestVoiceController=nil;
        BOOL cleaned=!local.length || ![[NSFileManager defaultManager] fileExistsAtPath:local];
        SHVoiceResult(@{@"version":[SHUtils appVersion],@"passed":@(passed),@"decodedOnDevice":@(converted),@"seconds":@(isfinite(seconds)?seconds:0),@"rate":@(rate),@"temporaryAudioRemoved":@(cleaned)});
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/10),dispatch_get_main_queue(),^{SHVoiceTick(generation,count+1);});
}
@implementation SHRegressionTests (VoiceIntegration)
+ (void)testVoiceForThreadNamed:(NSString *)name {
    NSUInteger generation=++SHVoiceTestGeneration;
    [SHTestVoiceController stopVoice];SHTestVoiceController=nil;
    [SHInstagram directInboxWithCursor:nil completion:^(NSArray *threads,NSString *cursor,NSError *error){
        if(generation!=SHVoiceTestGeneration)return;
        SHDirectThread *found=nil;
        for(SHDirectThread *thread in threads)if(name.length && [thread.title rangeOfString:name options:NSCaseInsensitiveSearch].location!=NSNotFound){found=thread;break;}
        if(!found){SHVoiceResult(@{@"passed":@NO,@"stage":@"find-thread",@"errorCode":@(error.code)});return;}
        [SHInstagram directThread:found.threadId cursor:nil completion:^(SHDirectThread *thread,NSString *cursor,NSError *error){
            if(generation!=SHVoiceTestGeneration)return;
            SHDirectMessage *voice=nil;
            for(SHDirectMessage *m in thread.messages)if(m.audioURL.length){voice=m;break;}
            if(!voice){SHVoiceResult(@{@"passed":@NO,@"stage":@"find-voice",@"errorCode":@(error.code)});return;}
            SHTestVoiceController=[[SHThreadViewController alloc] initWithThread:thread];
            [SHTestVoiceController playVoice:voice];
            SHVoiceTick(generation,0);
        }];
    }];
}
@end
