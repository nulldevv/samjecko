#import <Foundation/Foundation.h>
@interface SHRequestPolicy : NSObject
+ (BOOL)isInstagramURL:(NSURL *)url;
+ (BOOL)isAuthenticated:(NSDictionary *)headers;
+ (NSError *)blockedErrorForURL:(NSURL *)url headers:(NSDictionary *)headers;
+ (NSTimeInterval)pauseForStatus:(NSInteger)status json:(id)json headers:(NSDictionary *)headers now:(NSDate *)now;
+ (void)observeURL:(NSURL *)url status:(NSInteger)status json:(id)json headers:(NSDictionary *)headers authenticated:(BOOL)authenticated;
+ (void)clearForCurrentAccount;
@end
