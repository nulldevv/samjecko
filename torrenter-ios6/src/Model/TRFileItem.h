#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, TRFilePriority) {
    TRFilePrioritySkip = 0,
    TRFilePriorityLow = 1,
    TRFilePriorityNormal = 2,
    TRFilePriorityHigh = 3
};

@interface TRFileItem : NSObject

@property (nonatomic, assign) NSUInteger index;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *path;
@property (nonatomic, assign) unsigned long long size;
@property (nonatomic, assign) unsigned long long offset;
@property (nonatomic, assign) unsigned long long downloadedBytes;
@property (nonatomic, assign) BOOL selected;
@property (nonatomic, assign) TRFilePriority priority;

@property (nonatomic, readonly) double progress;
@property (nonatomic, readonly) BOOL isComplete;

- (instancetype)initWithDictionary:(NSDictionary *)dict index:(NSUInteger)index offset:(unsigned long long)offset;
- (NSDictionary *)dictionaryRepresentation;

@end
