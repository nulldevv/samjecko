#import "TRFileItem.h"

@implementation TRFileItem

- (instancetype)initWithDictionary:(NSDictionary *)dict index:(NSUInteger)index offset:(unsigned long long)offset
{
    self = [super init];
    if (self) {
        _index = index;
        _offset = offset;
        id lenVal = [dict objectForKey:@"length"] ?: [dict objectForKey:@"size"];
        _size = [lenVal unsignedLongLongValue];
        
        id pathVal = [dict objectForKey:@"path"];
        if ([pathVal isKindOfClass:[NSArray class]]) {
            _path = [(NSArray *)pathVal componentsJoinedByString:@"/"];
            _name = [(NSArray *)pathVal lastObject];
        } else if ([pathVal isKindOfClass:[NSString class]]) {
            _path = (NSString *)pathVal;
            _name = [_path lastPathComponent];
        } else {
            _path = [dict objectForKey:@"name"] ?: [NSString stringWithFormat:@"file_%lu", (unsigned long)index];
            _name = [_path lastPathComponent];
        }

        _downloadedBytes = [[dict objectForKey:@"downloadedBytes"] unsignedLongLongValue];
        _selected = [dict objectForKey:@"selected"] ? [[dict objectForKey:@"selected"] boolValue] : YES;
        _priority = [dict objectForKey:@"priority"] ? [[dict objectForKey:@"priority"] integerValue] : TRFilePriorityNormal;
    }
    return self;
}

- (double)progress
{
    if (_size == 0) return 1.0;
    double p = (double)_downloadedBytes / (double)_size;
    return (p > 1.0) ? 1.0 : (p < 0.0 ? 0.0 : p);
}

- (BOOL)isComplete
{
    return (_downloadedBytes >= _size);
}

- (NSDictionary *)dictionaryRepresentation
{
    return @{
        @"index": @(_index),
        @"name": _name ?: @"",
        @"path": _path ?: @"",
        @"size": @(_size),
        @"offset": @(_offset),
        @"downloadedBytes": @(_downloadedBytes),
        @"selected": @(_selected),
        @"priority": @(_priority)
    };
}

@end
