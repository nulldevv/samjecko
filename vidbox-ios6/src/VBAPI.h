#import <Foundation/Foundation.h>
#import "CVHTTP.h"

NSString *VBText(NSString *cs, NSString *en);
NSString *VBAbsolute(NSString *path);

@interface VBAPI : NSObject
+ (CVHTTPTask *)catalog:(NSString *)url completion:(void (^)(NSArray *items, NSString *next, NSError *error))completion;
+ (CVHTTPTask *)detail:(NSDictionary *)item completion:(void (^)(NSDictionary *detail, NSError *error))completion;
+ (CVHTTPTask *)episode:(NSDictionary *)episode completion:(void (^)(NSArray *providers, NSError *error))completion;
+ (CVHTTPTask *)resolve:(NSString *)embed completion:(void (^)(NSArray *sources, NSError *error))completion;
+ (CVHTTPTask *)playlist:(NSDictionary *)source completion:(void (^)(NSArray *sources, NSError *error))completion;
+ (NSArray *)library:(NSString *)key;
+ (BOOL)contains:(NSDictionary *)item key:(NSString *)key;
+ (void)toggle:(NSDictionary *)item key:(NSString *)key;
+ (void)remember:(NSDictionary *)item;
@end
