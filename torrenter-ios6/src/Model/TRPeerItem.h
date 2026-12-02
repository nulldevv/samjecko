#import <Foundation/Foundation.h>

@interface TRPeerItem : NSObject

@property (nonatomic, copy) NSString *ip;
@property (nonatomic, assign) NSInteger port;
@property (nonatomic, copy) NSString *client;
@property (nonatomic, copy) NSString *flags;
@property (nonatomic, assign) double downloadSpeed;
@property (nonatomic, assign) double uploadSpeed;
@property (nonatomic, assign) double progress;
@property (nonatomic, strong) NSDate *lastActivity;

- (instancetype)initWithIP:(NSString *)ip port:(NSInteger)port;

@end
