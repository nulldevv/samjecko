#import "TRPeerItem.h"

@implementation TRPeerItem

- (instancetype)initWithIP:(NSString *)ip port:(NSInteger)port
{
    self = [super init];
    if (self) {
        _ip = [ip copy];
        _port = port;
        _client = @"BitTorrent Client";
        _flags = @"D";
        _downloadSpeed = 0.0;
        _uploadSpeed = 0.0;
        _progress = 0.0;
        _lastActivity = [NSDate date];
    }
    return self;
}

@end
