// WPQueueItem.h - Track inside the Now Playing queue.
#import <Foundation/Foundation.h>

@interface WPQueueItem : NSObject

@property (nonatomic, assign) NSInteger index;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy) NSString *album;
@property (nonatomic, assign) NSInteger durationMs;

+ (instancetype)itemFromDictionary:(NSDictionary *)dict defaultIndex:(NSInteger)idx;
- (NSString *)formattedDuration;

@end
