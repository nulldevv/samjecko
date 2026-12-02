#import <Foundation/Foundation.h>
#import "PCRequestRecord.h"

typedef NS_ENUM(NSInteger, PCMethodFilter) {
    PCMethodFilterAll     = 0,
    PCMethodFilterGET     = 1,
    PCMethodFilterPOST    = 2,
    PCMethodFilterTLS     = 3,
    PCMethodFilterErrors  = 4,
};

@interface PCCaptureStore : NSObject

+ (instancetype)sharedStore;

- (void)loadFromDisk;
- (void)saveToDisk;
- (void)ingestSpoolFile;

- (void)addOrUpdateRecord:(PCRequestRecord *)record;
- (void)ingestJSONDictionary:(NSDictionary *)dict;
- (void)clearAll;
- (void)loadSampleTraffic;

- (NSArray *)allRecords;
- (NSArray *)recordsFilteredByQuery:(NSString *)query
                       methodFilter:(PCMethodFilter)methodFilter
                        appBundleId:(NSString *)appBundleId
                               host:(NSString *)hostFilter;

- (NSArray *)appSummaries;   // Array of NSDictionary: bundleId, appName, count, getCount, postCount, errorCount, bytes
- (NSArray *)hostSummaries;  // Array of NSDictionary: host, count, getCount, postCount, errorCount, bytes

- (long long)totalBytesCaptured;

@end
