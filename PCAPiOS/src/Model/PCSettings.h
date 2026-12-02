#import <Foundation/Foundation.h>

@interface PCSettings : NSObject

@property (nonatomic) BOOL captureEnabled;
@property (nonatomic) BOOL hookEnabled;
@property (nonatomic) BOOL proxyEnabled;
@property (nonatomic) BOOL backgroundKeepAlive;
@property (nonatomic) BOOL captureBodies;
@property (nonatomic) BOOL verifyTLS;
@property (nonatomic) NSInteger proxyPort;
@property (nonatomic) NSInteger collectorPort;
@property (nonatomic, copy) NSString *filterBundleId;   // nil or "" = all apps
@property (nonatomic, strong) NSDictionary *hostRewriteRules; // oldHost -> newHost

+ (instancetype)sharedSettings;
- (void)save;
- (void)setRewriteTarget:(NSString *)targetHost forHost:(NSString *)sourceHost;
- (void)removeRewriteForHost:(NSString *)sourceHost;
- (NSString *)rewrittenHostForHost:(NSString *)sourceHost;

@end
