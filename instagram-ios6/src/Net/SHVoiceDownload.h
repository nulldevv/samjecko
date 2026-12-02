#import "SHHTTP.h"
@interface SHVoiceDownload : NSObject
+ (SHHTTPTask *)decodedVoiceAtURL:(NSURL *)url completion:(void (^)(NSURL *localURL,NSError *error))completion;
@end
