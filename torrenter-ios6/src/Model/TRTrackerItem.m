#import "TRTrackerItem.h"

@implementation TRTrackerItem

- (instancetype)initWithURL:(NSString *)url tier:(NSInteger)tier
{
    self = [super init];
    if (self) {
        _url = [url copy];
        _tier = tier;
        _status = TRTrackerStatusNotContacted;
        _statusMessage = @"Not announced yet";
        _seeders = 0;
        _leechers = 0;
        _nextInterval = 1800; // 30 minutes default
    }
    return self;
}

@end
