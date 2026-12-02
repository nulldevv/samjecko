#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSFoundationCompatibility.h"
#import <objc/runtime.h>

static void TSAddMissing(Class cls, SEL destination, SEL implementation)
{
    if (class_getInstanceMethod(cls, destination)) return;
    Method method = class_getInstanceMethod(cls, implementation);
    class_addMethod(cls, destination, method_getImplementation(method), method_getTypeEncoding(method));
}

@implementation NSArray (TSEarlierFoundation)
+ (void)load
{
    TSAddMissing(self, @selector(firstObject), @selector(ts_firstObject));
    TSAddMissing(self, @selector(objectAtIndexedSubscript:), @selector(objectAtIndex:));
}
- (id)ts_firstObject { return self.count ? [self objectAtIndex:0] : nil; }
@end

@implementation NSMutableArray (TSEarlierFoundation)
+ (void)load { TSAddMissing(self, @selector(setObject:atIndexedSubscript:), @selector(ts_setObject:atIndex:)); }
- (void)ts_setObject:(id)object atIndex:(NSUInteger)index
{
    if (index == self.count) [self addObject:object];
    else [self replaceObjectAtIndex:index withObject:object];
}
@end

@implementation NSDictionary (TSEarlierFoundation)
+ (void)load { TSAddMissing(self, @selector(objectForKeyedSubscript:), @selector(objectForKey:)); }
@end

@implementation NSMutableDictionary (TSEarlierFoundation)
+ (void)load { TSAddMissing(self, @selector(setObject:forKeyedSubscript:), @selector(ts_setObject:forKey:)); }
- (void)ts_setObject:(id)object forKey:(id<NSCopying>)key
{
    if (object) [self setObject:object forKey:key];
    else [self removeObjectForKey:key];
}
@end

NSDictionary *TSFoundationCompatibilityTest(void) {
    NSMutableArray *array = [NSMutableArray array];
    [array ts_setObject:@"first" atIndex:0];
    [array ts_setObject:@"replacement" atIndex:0];
    [array ts_setObject:@"second" atIndex:1];
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    [dict ts_setObject:@"value" forKey:@"key"];
    [dict ts_setObject:nil forKey:@"key"];
    return @{
        @"arrayAppendReplace": @(array.count == 2 && [[array objectAtIndex:0] isEqual:@"replacement"]),
        @"nilRemovesDictionaryValue": @(dict.count == 0),
        @"firstObjectEmpty": @([[@[] copy] ts_firstObject] == nil),
        @"firstObjectValue": @([[array ts_firstObject] isEqual:@"replacement"])
    };
}
