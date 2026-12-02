// WPServerInfo.h - MusicBee server information (discovered or configured).
#import <Foundation/Foundation.h>

@interface WPServerInfo : NSObject

@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *host;
@property (nonatomic, assign) NSInteger port;
@property (nonatomic, assign) BOOL isManual;

+ (instancetype)serverWithName:(NSString *)name host:(NSString *)host port:(NSInteger)port;

@end
