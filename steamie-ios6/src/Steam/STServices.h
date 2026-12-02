#import "STSteam.h"

NSString *STID(NSDictionary *game);
NSString *STMoney(NSDictionary *game);
NSString *STDate(double timestamp);
NSString *STSID(void);
NSString *STSIDFromAccount(id account);
NSString *STSafeURL(NSString *value);
NSDictionary *STNormalizeItem(NSDictionary *item);

@interface STData : NSObject
+ (id)cached:(NSString *)key;
+ (void)cache:(id)value key:(NSString *)key;
+ (NSDate *)cacheDate:(NSString *)key;
+ (id)value:(NSString *)key fallback:(id)fallback;
+ (void)setValue:(id)value key:(NSString *)key;
+ (NSArray *)favorites;
+ (void)toggleFavorite:(NSString *)appid;
+ (NSDictionary *)collections;
+ (void)setCollection:(NSString *)name appids:(NSArray *)appids;
+ (void)deleteCollection:(NSString *)name;
+ (NSString *)imagePath:(NSString *)url;
+ (BOOL)lowData;
+ (void)clearCache;
+ (void)pruneImages;
+ (void)cacheUsage:(void (^)(unsigned long long bytes))completion;
@end

@interface STServices : NSObject
+ (STNHTTPTask *)call:(NSString *)service
               method:(NSString *)method
               fields:(NSDictionary *)fields
                 auth:(BOOL)auth
                write:(BOOL)write
           completion:(STResult)completion;
+ (STNHTTPTask *)legacy:(NSString *)service
                 method:(NSString *)method
                version:(NSInteger)version
                 fields:(NSDictionary *)fields
                   auth:(BOOL)auth
             completion:(STResult)completion;
+ (STNHTTPTask *)catalog:(NSArray *)ids completion:(STResult)completion;
+ (STNHTTPTask *)store:(NSString *)section
                 query:(NSString *)query
               filters:(NSDictionary *)filters
                  page:(NSUInteger)page
            completion:(STResult)completion;
+ (STNHTTPTask *)details:(NSString *)appid completion:(STResult)completion;
+ (STNHTTPTask *)library:(NSString *)steamid completion:(STResult)completion;
+ (STNHTTPTask *)wishlist:(NSString *)steamid completion:(STResult)completion;
+ (STNHTTPTask *)setWishlist:(NSString *)appid present:(BOOL)present completion:(STResult)completion;
+ (STNHTTPTask *)cart:(STResult)completion;
+ (STNHTTPTask *)addPackage:(NSNumber *)packageid completion:(STResult)completion;
+ (STNHTTPTask *)removeCartLine:(NSString *)line completion:(STResult)completion;
+ (STNHTTPTask *)reviews:(NSString *)appid
                 filters:(NSDictionary *)filters
                  cursor:(NSString *)cursor
              completion:(STResult)completion;
+ (STNHTTPTask *)players:(NSArray *)steamids completion:(STResult)completion;
+ (STNHTTPTask *)friends:(NSString *)steamid completion:(STResult)completion;
+ (STNHTTPTask *)achievements:(NSString *)appid steamid:(NSString *)steamid completion:(STResult)completion;
+ (STNHTTPTask *)news:(NSString *)appid completion:(STResult)completion;
+ (STNHTTPTask *)profile:(NSString *)identifier completion:(STResult)completion;
+ (STNHTTPTask *)activity:(STResult)completion;
+ (STNHTTPTask *)messages:(NSString *)friendID completion:(STResult)completion;
+ (STNHTTPTask *)send:(NSString *)text to:(NSString *)friendID completion:(STResult)completion;
+ (STNHTTPTask *)groupMessages:(NSString *)group room:(NSString *)room completion:(STResult)completion;
+ (STNHTTPTask *)send:(NSString *)text
                group:(NSString *)group
                 room:(NSString *)room
           completion:(STResult)completion;
+ (STNHTTPTask *)comments:(NSString *)steamid completion:(STResult)completion;
+ (STNHTTPTask *)postComment:(NSString *)text steamid:(NSString *)steamid completion:(STResult)completion;
+ (void)checkSales;
@end
