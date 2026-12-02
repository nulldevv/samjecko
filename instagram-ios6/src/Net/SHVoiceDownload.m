#import "SHVoiceDownload.h"
#import "SHHTTPRequest.h"
#import "SHVoiceDecoder.h"
#import "SHSettings.h"
#import "SHCommon.h"

@implementation SHVoiceDownload
+ (SHHTTPTask *)decodedVoiceAtURL:(NSURL *)url completion:(void (^)(NSURL *,NSError *))completion {
    SHHTTPTask *task=[[SHHTTPTask alloc] init];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{
        NSURL *current=url,*local=nil;
        NSError *failure=nil;
        for(int hop=0;hop<6 && !task.isCancelled;hop++) {
            if(!current.host.length || ![@[@"https",@"http"] containsObject:current.scheme.lowercaseString]) {failure=SHMakeError(SHErrorBadResponse,L(@"Couldn't play the voice message."));break;}
            SHHTTPRequest *request=[[SHHTTPRequest alloc] initWithMethod:@"GET" URL:current];
            request.verifyTLS=[SHSettings verifyTLS];request.connectTimeout=15;request.readTimeout=30;request.highPriority=YES;
            __weak SHHTTPRequest *weak=request;
            task.cancelBlock=^{[weak cancel];};
            NSMutableData *body=[NSMutableData data];
            __block BOOL tooLarge=NO;
            request.onHeaders=^(NSInteger status,NSDictionary *headers){if([[headers objectForKey:@"content-length"] longLongValue]>16*1024*1024){tooLarge=YES;[weak cancel];}};
            request.onData=^(NSData *chunk){if(chunk.length>16*1024*1024-body.length){tooLarge=YES;[weak cancel];}else[body appendData:chunk];};
            __block NSError *networkError=nil;request.onComplete=^(NSError *e){networkError=e;};
            if(task.isCancelled)break;
            [request runSynchronously];
            if(task.isCancelled)break;
            if(tooLarge){failure=SHMakeError(SHErrorBadResponse,L(@"Couldn't play the voice message."));break;}
            if(networkError){failure=networkError;break;}
            if(request.statusCode>=300 && request.statusCode<400) {
                NSString *location=[request.responseHeaders objectForKey:@"location"];
                current=location.length?[[NSURL URLWithString:location relativeToURL:current] absoluteURL]:nil;
                continue;
            }
            if(request.statusCode!=200){failure=SHMakeError(request.statusCode,L(@"Couldn't play the voice message."));break;}
            local=[SHVoiceDecoder decodeOpusData:body cancelled:^BOOL{return task.isCancelled;} error:&failure];
            break;
        }
        task.cancelBlock=nil;
        if(task.isCancelled){if(local)[[NSFileManager defaultManager] removeItemAtURL:local error:nil];return;}
        if(!local && !failure)failure=SHMakeError(SHErrorBadResponse,L(@"Couldn't play the voice message."));
        SHMain(^{if(task.isCancelled){if(local)[[NSFileManager defaultManager] removeItemAtURL:local error:nil];return;}if(completion)completion(local,failure);});
    });
    return task;
}
@end
