#import "ALCommon.h"
#import "ALUtils.h"
#import "STNCommon.h"
#import "STNHTTP.h"
NSString *STText(NSString *english, NSString *czech);
NSString *STLanguage(void);
NSString *STCountry(void);
NSString *STPlain(NSString *html);
typedef void (^STResult)(id value, NSError *error);
@interface STAPI : NSObject
+ (STNHTTPTask *)store:(NSString *)query completion:(STResult)completion;
+ (STNHTTPTask *)details:(NSString *)appid completion:(STResult)completion;
+ (STNHTTPTask *)reviews:(NSString *)appid completion:(STResult)completion;
+ (STNHTTPTask *)auth:(NSString *)method fields:(NSDictionary *)fields completion:(STResult)completion;
+ (STNHTTPTask *)library:(STResult)completion;
+ (STNHTTPTask *)profile:(NSString *)steamid completion:(STResult)completion;
@end
@interface STAccounts : NSObject
+ (NSArray *)all;
+ (NSDictionary *)active;
+ (void)select:(NSString *)steamid;
+ (BOOL)saveLogin:(NSDictionary *)response error:(NSError **)error;
+ (void)remove:(NSString *)steamid;
+ (void)token:(STResult)completion;
@end
