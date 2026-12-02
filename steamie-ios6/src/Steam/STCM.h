#import "STSteam.h"

// Steam's authenticated CM transport for group-chat methods not exposed by WebAPI.
// One TLS worker owns all reads/writes; tokens/nonces remain in memory only.
@interface STCM : NSObject
+ (STNHTTPTask *)call:(NSString *)method fields:(NSDictionary *)fields completion:(STResult)completion;
@end
