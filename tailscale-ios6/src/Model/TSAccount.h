#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, TSAccountType) {
    TSAccountTypeTailscale = 0,
    TSAccountTypeHeadscale = 1,
    TSAccountTypeLocalDaemon = 2,
    TSAccountTypeDemo = 3,
};

@interface TSAccount : NSObject

@property (nonatomic) TSAccountType accountType;
@property (nonatomic, copy) NSString *serverURL;
@property (nonatomic, copy) NSString *tailnet;
@property (nonatomic, copy) NSString *apiKey;
@property (nonatomic, copy) NSString *selectedExitNodeId;
@property (nonatomic, strong) NSDate *lastSyncDate;

+ (instancetype)sharedAccount;

- (void)load;
- (void)save;
- (void)clear;
- (BOOL)isConfigured;
- (NSString *)effectiveBaseURL;

@end
