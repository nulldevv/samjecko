#import <Foundation/Foundation.h>
@class S6Track;
@interface S6DownloadManager : NSObject
+ (instancetype)shared;
@property (nonatomic) BOOL paused;
@property (nonatomic, readonly) NSArray *jobs;
- (void)enqueueTracks:(NSArray *)tracks context:(NSString *)uri title:(NSString *)title;
- (void)refreshCollection:(NSDictionary *)collection;
- (void)retryFailed;
- (void)removeURI:(NSString *)uri;
- (void)cancelAll;
@end
