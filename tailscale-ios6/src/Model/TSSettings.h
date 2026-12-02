#import <Foundation/Foundation.h>

@interface TSSettings : NSObject

@property (nonatomic) BOOL isDarkMode;
@property (nonatomic) NSInteger autoRefreshInterval; // 0, 15, 30, 60
@property (nonatomic) BOOL showOfflineNodes;
@property (nonatomic) NSInteger defaultPingCount;
@property (nonatomic, copy) NSString *tailnetDNSDomain;

+ (instancetype)sharedSettings;
- (void)save;

@end
