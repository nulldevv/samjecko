#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TRFoundationCompatibility.h"
#import <objc/runtime.h>

static void TRAddMissing(Class cls, SEL destination, SEL implementation)
{
    if (class_getInstanceMethod(cls, destination)) return;
    Method method = class_getInstanceMethod(cls, implementation);
    class_addMethod(cls, destination, method_getImplementation(method), method_getTypeEncoding(method));
}

@implementation NSArray (TREarlierFoundation)
+ (void)load
{
    TRAddMissing(self, @selector(firstObject), @selector(tr_firstObject));
    TRAddMissing(self, @selector(objectAtIndexedSubscript:), @selector(objectAtIndex:));
}
- (id)tr_firstObject { return self.count ? [self objectAtIndex:0] : nil; }
@end

@implementation NSMutableArray (TREarlierFoundation)
+ (void)load { TRAddMissing(self, @selector(setObject:atIndexedSubscript:), @selector(tr_setObject:atIndex:)); }
- (void)tr_setObject:(id)object atIndex:(NSUInteger)index
{
    if (index == self.count) [self addObject:object];
    else [self replaceObjectAtIndex:index withObject:object];
}
@end

@implementation NSDictionary (TREarlierFoundation)
+ (void)load { TRAddMissing(self, @selector(objectForKeyedSubscript:), @selector(objectForKey:)); }
@end

@implementation NSMutableDictionary (TREarlierFoundation)
+ (void)load { TRAddMissing(self, @selector(setObject:forKeyedSubscript:), @selector(tr_setObject:forKey:)); }
- (void)tr_setObject:(id)object forKey:(id<NSCopying>)key
{
    if (object) [self setObject:object forKey:key];
    else [self removeObjectForKey:key];
}
@end

NSDictionary *TRFoundationCompatibilityTest(void) {
    NSMutableArray *array = [NSMutableArray array];
    [array tr_setObject:@"first" atIndex:0];
    [array tr_setObject:@"replacement" atIndex:0];
    [array tr_setObject:@"second" atIndex:1];
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    [dict tr_setObject:@"value" forKey:@"key"];
    [dict tr_setObject:nil forKey:@"key"];
    return @{
        @"arrayAppendReplace": @(array.count == 2 && [[array objectAtIndex:0] isEqual:@"replacement"]),
        @"nilRemovesDictionaryValue": @(dict.count == 0),
        @"firstObjectEmpty": @([[@[] copy] tr_firstObject] == nil),
        @"firstObjectValue": @([[array tr_firstObject] isEqual:@"replacement"])
    };
}
