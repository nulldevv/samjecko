#import <Foundation/Foundation.h>

@interface TSDERPRegion : NSObject

@property (nonatomic) NSInteger regionId;
@property (nonatomic, copy) NSString *regionCode;
@property (nonatomic, copy) NSString *regionName;
@property (nonatomic, copy) NSString *hostName;
@property (nonatomic, copy) NSString *ipv4;
@property (nonatomic) NSInteger latencyMs;
@property (nonatomic) BOOL isProbing;
@property (nonatomic, copy) NSString *probeStatus;

+ (instancetype)regionWithId:(NSInteger)regId code:(NSString *)code name:(NSString *)name host:(NSString *)host ip:(NSString *)ip;
+ (NSArray *)defaultRegions;

@end
