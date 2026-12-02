#import <Foundation/Foundation.h>
@interface SHVoiceDecoder : NSObject
+ (NSURL *)decodeOpusData:(NSData *)data cancelled:(BOOL (^)(void))cancelled error:(NSError **)error;
@end
