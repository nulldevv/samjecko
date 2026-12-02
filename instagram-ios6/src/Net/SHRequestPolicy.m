#import "SHRequestPolicy.h"
#import "SHCommon.h"
#import "SHSettings.h"
#include <math.h>

@implementation SHRequestPolicy
+ (BOOL)isInstagramURL:(NSURL *)url {
    NSString *host = url.host.lowercaseString;
    return [host isEqualToString:@"instagram.com"] || [host hasSuffix:@".instagram.com"];
}
+ (BOOL)isAuthenticated:(NSDictionary *)headers {
    for (NSString *key in headers)
        if ([key caseInsensitiveCompare:@"Authorization"] == NSOrderedSame && SHStr([headers objectForKey:key]).length) return YES;
    return NO;
}
+ (NSString *)key { return [@"requestPause." stringByAppendingString:[SHSettings userId] ?: @""]; }
+ (NSTimeInterval)pauseForStatus:(NSInteger)status json:(id)json headers:(NSDictionary *)headers now:(NSDate *)now {
    NSDictionary *d = SHDict(json);
    NSString *reason = SHStr([d objectForKey:@"message"]);
    NSString *type = SHStr([d objectForKey:@"error_type"]);
    BOOL feedback = [reason isEqualToString:@"feedback_required"] || [type isEqualToString:@"feedback_required"] || SHBool([d objectForKey:@"spam"]);
    if (status != 429 && !feedback) return 0;
    NSTimeInterval pause = feedback ? 900 : 300;
    for (NSString *key in headers) {
        if ([key caseInsensitiveCompare:@"Retry-After"] != NSOrderedSame) continue;
        NSString *value = SHStr([headers objectForKey:key]);
        NSTimeInterval seconds = value.doubleValue;
        if (seconds <= 0) {
            NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
            formatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
            formatter.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
            formatter.dateFormat = @"EEE',' dd MMM yyyy HH':'mm':'ss zzz";
            seconds = [[formatter dateFromString:value] timeIntervalSinceDate:now];
        }
        if (seconds > 0) pause = MAX(pause, seconds);
    }
    return pause;
}
+ (NSError *)blockedErrorForURL:(NSURL *)url headers:(NSDictionary *)headers {
    if (![self isInstagramURL:url] || ![self isAuthenticated:headers] || [url.path hasSuffix:@"/accounts/logout/"]) return nil;
    NSTimeInterval remaining = [[NSUserDefaults standardUserDefaults] doubleForKey:[self key]] - [[NSDate date] timeIntervalSince1970];
    if (remaining <= 0) return nil;
    return SHMakeError(429, [NSString stringWithFormat:L(@"Instagram paused requests. Try again in %ld min."), (long)ceil(remaining / 60)]);
}
+ (void)observeURL:(NSURL *)url status:(NSInteger)status json:(id)json headers:(NSDictionary *)headers authenticated:(BOOL)authenticated {
    if (!authenticated || ![self isInstagramURL:url]) return;
    NSDate *now = [NSDate date];
    NSTimeInterval pause = [self pauseForStatus:status json:json headers:headers now:now];
    if (pause <= 0) return;
    @synchronized(self) {
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        NSString *key = [self key];
        [defaults setDouble:MAX([defaults doubleForKey:key], now.timeIntervalSince1970 + pause) forKey:key];
        [defaults synchronize];
    }
}
+ (void)clearForCurrentAccount { [[NSUserDefaults standardUserDefaults] removeObjectForKey:[self key]]; }
@end
