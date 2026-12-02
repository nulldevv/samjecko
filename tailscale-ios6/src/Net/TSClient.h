#import <Foundation/Foundation.h>
#import "TSNode.h"
#import "TSAccount.h"
#import "TSDERPRegion.h"

typedef void (^TSNodesCallback)(NSArray *nodes, NSError *error);
typedef void (^TSDeviceCallback)(TSNode *node, NSError *error);
typedef void (^TSActionCallback)(BOOL success, NSError *error);
typedef void (^TSDERPCallback)(NSArray *regions, NSError *error);
typedef void (^TSDNSCallback)(NSDictionary *dnsInfo, NSError *error);

@interface TSClient : NSObject

@property (nonatomic, readonly) NSArray *cachedNodes;
@property (nonatomic, readonly) BOOL isOffline;
@property (nonatomic, readonly) BOOL isLoading;

+ (instancetype)sharedClient;

- (void)fetchNodesWithCompletion:(TSNodesCallback)completion;
- (void)fetchDeviceDetails:(NSString *)nodeId completion:(TSDeviceCallback)completion;
- (void)setDeviceAuthorized:(NSString *)nodeId authorized:(BOOL)authorized completion:(TSActionCallback)completion;
- (void)deleteDevice:(NSString *)nodeId completion:(TSActionCallback)completion;
- (void)setDeviceRoutes:(NSString *)nodeId routes:(NSArray *)routes completion:(TSActionCallback)completion;
- (void)fetchDERPMapWithCompletion:(TSDERPCallback)completion;
- (void)fetchDNSPreferencesWithCompletion:(TSDNSCallback)completion;

- (void)loadCachedNodes;
- (void)clearCache;

@end
