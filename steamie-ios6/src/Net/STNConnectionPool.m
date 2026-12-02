#import "STNConnectionPool.h"
#import "STNTLSSocket.h"
#import "STNCommon.h"

static const NSTimeInterval STNIdleTimeout = 25;     // most servers drop idle connections after 5 to 60 s
static const NSUInteger STNMaxIdlePerKey = 6;
static const NSUInteger STNMaxIdleTotal = 24;

@interface STNPooledConnection : NSObject
@property (nonatomic, strong) STNTLSSocket *socket;
@property (nonatomic) NSTimeInterval lastUsed;
@end

@implementation STNPooledConnection
@end

@implementation STNConnectionPool {
    NSMutableDictionary *_idle;     // key -> NSMutableArray<STNPooledConnection>
    NSUInteger _count;
    NSUInteger _reuses;
}

+ (instancetype)shared
{
    static STNConnectionPool *pool;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ pool = [[STNConnectionPool alloc] init]; });
    return pool;
}

- (instancetype)init
{
    self = [super init];
    if (self) _idle = [NSMutableDictionary dictionary];
    return self;
}

// Must be called with the lock held. Moves expired connections into `dead`.
- (void)pruneLocked:(NSMutableArray *)dead
{
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    NSMutableArray *emptyKeys = [NSMutableArray array];
    for (NSString *key in _idle) {
        NSMutableArray *list = _idle[key];
        for (NSInteger i = (NSInteger)list.count - 1; i >= 0; i--) {
            STNPooledConnection *c = list[(NSUInteger)i];
            if (now - c.lastUsed > STNIdleTimeout) {
                [dead addObject:c.socket];
                [list removeObjectAtIndex:(NSUInteger)i];
                _count--;
            }
        }
        if (!list.count) [emptyKeys addObject:key];
    }
    [_idle removeObjectsForKeys:emptyKeys];
}

- (STNTLSSocket *)checkoutSocketForKey:(NSString *)key
{
    if (!key) return nil;
    NSMutableArray *dead = [NSMutableArray array];
    STNTLSSocket *result = nil;
    @synchronized (self) {
        [self pruneLocked:dead];
        NSMutableArray *list = _idle[key];
        while (list.count && !result) {
            STNPooledConnection *c = [list lastObject];
            [list removeLastObject];
            _count--;
            if ([c.socket isLikelyAlive]) result = c.socket;
            else [dead addObject:c.socket];
        }
        if (result) _reuses++;
    }
    for (STNTLSSocket *s in dead) [s close];
    return result;
}

- (void)checkinSocket:(STNTLSSocket *)socket forKey:(NSString *)key
{
    if (!socket || !key) return;
    NSMutableArray *dead = [NSMutableArray array];
    @synchronized (self) {
        [self pruneLocked:dead];
        NSMutableArray *list = _idle[key];
        if (!list) {
            list = [NSMutableArray array];
            _idle[key] = list;
        }
        if (list.count >= STNMaxIdlePerKey || _count >= STNMaxIdleTotal) {
            [dead addObject:socket];
        } else {
            STNPooledConnection *c = [[STNPooledConnection alloc] init];
            c.socket = socket;
            c.lastUsed = [NSDate timeIntervalSinceReferenceDate];
            [list addObject:c];
            _count++;
        }
    }
    for (STNTLSSocket *s in dead) [s close];
}

- (void)drain
{
    NSMutableArray *dead = [NSMutableArray array];
    @synchronized (self) {
        for (NSString *key in _idle) {
            for (STNPooledConnection *c in _idle[key]) [dead addObject:c.socket];
        }
        [_idle removeAllObjects];
        _count = 0;
    }
    for (STNTLSSocket *s in dead) [s close];
    if (dead.count) STNLog(@"Connection pool drained (%lu closed)", (unsigned long)dead.count);
}

- (NSUInteger)idleCount
{
    @synchronized (self) { return _count; }
}

- (NSUInteger)reuseCount
{
    @synchronized (self) { return _reuses; }
}

@end
