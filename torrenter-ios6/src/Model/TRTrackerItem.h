#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, TRTrackerStatus) {
    TRTrackerStatusNotContacted = 0,
    TRTrackerStatusUpdating = 1,
    TRTrackerStatusWorking = 2,
    TRTrackerStatusError = 3
};

@interface TRTrackerItem : NSObject

@property (nonatomic, copy) NSString *url;
@property (nonatomic, assign) NSInteger tier;
@property (nonatomic, assign) TRTrackerStatus status;
@property (nonatomic, copy) NSString *statusMessage;
@property (nonatomic, assign) NSInteger seeders;
@property (nonatomic, assign) NSInteger leechers;
@property (nonatomic, strong) NSDate *lastAnnounce;
@property (nonatomic, assign) NSTimeInterval nextInterval;

- (instancetype)initWithURL:(NSString *)url tier:(NSInteger)tier;

@end
