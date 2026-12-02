#import <Foundation/Foundation.h>
@class S6Track, S6PlaybackItem;
extern NSString * const S6DownloadsDidChangeNotification;
// Account-scoped persistent data. All entry points are safe on worker threads.
@interface S6OfflineStore : NSObject
+ (NSDictionary *)selfTest;
+ (NSString *)accountID;
+ (NSString *)canonicalKey:(id)object;
+ (void)cacheData:(NSData *)data key:(NSString *)key account:(NSString *)account;
+ (BOOL)saveItem:(S6PlaybackItem *)item account:(NSString *)account error:(NSError **)error;
+ (void)pinArtwork:(NSData *)data url:(NSString *)url;
+ (NSData *)artwork:(NSString *)url;
+ (NSString *)root;
+ (NSData *)cachedData:(NSString *)key;
+ (void)cacheData:(NSData *)data key:(NSString *)key;
+ (NSArray *)downloads;
+ (NSDictionary *)downloadForURI:(NSString *)uri;
+ (NSData *)audioForURI:(NSString *)uri;
+ (BOOL)saveItem:(S6PlaybackItem *)item error:(NSError **)error;
+ (void)removeURI:(NSString *)uri;
+ (void)deleteAccountData;
+ (NSDictionary *)storageUsage;
+ (void)saveCollection:(NSString *)uri title:(NSString *)title tracks:(NSArray *)tracks;
+ (NSArray *)collections;
+ (void)removeCollection:(NSString *)uri;
+ (NSArray *)search:(NSString *)query;
@end
