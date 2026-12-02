#import <Foundation/Foundation.h>

@interface TSNode : NSObject <NSCopying>

@property (nonatomic, copy) NSString *nodeId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *hostname;
@property (nonatomic, copy) NSString *user;
@property (nonatomic, copy) NSString *os;
@property (nonatomic, copy) NSString *clientVersion;
@property (nonatomic, strong) NSArray *addresses;
@property (nonatomic, strong) NSArray *endpoints;
@property (nonatomic, readonly) NSString *primaryIPv4;
@property (nonatomic, readonly) NSString *primaryIPv6;
@property (nonatomic, readonly) NSString *fqdn;
@property (nonatomic) BOOL isOnline;
@property (nonatomic) BOOL isExitNode;
@property (nonatomic) BOOL isExitNodeOption;
@property (nonatomic) BOOL isSubnetRouter;
@property (nonatomic, strong) NSArray *advertisedRoutes;
@property (nonatomic, strong) NSArray *enabledRoutes;
@property (nonatomic, strong) NSArray *tags;
@property (nonatomic) BOOL isAuthorized;
@property (nonatomic) BOOL isExternal;
@property (nonatomic, strong) NSDate *lastSeen;
@property (nonatomic, strong) NSDate *created;
@property (nonatomic, strong) NSDate *expires;
@property (nonatomic) BOOL keyExpiryDisabled;
@property (nonatomic, copy) NSString *derpRegion;
@property (nonatomic) NSInteger latencyMs;
@property (nonatomic) BOOL sshEnabled;
@property (nonatomic, copy) NSString *machineKey;
@property (nonatomic, copy) NSString *nodeKey;

+ (instancetype)nodeFromTailscaleDictionary:(NSDictionary *)dict;
+ (instancetype)nodeFromHeadscaleDictionary:(NSDictionary *)dict;
+ (instancetype)nodeFromLocalStatusDictionary:(NSDictionary *)dict peerKey:(NSString *)key;
+ (NSArray *)sampleNodes;

- (NSDictionary *)dictionaryRepresentation;
- (NSString *)osDisplayName;
- (NSString *)statusDescription;
- (NSString *)directEndpointHost;
- (int)directEndpointPort;

@end
