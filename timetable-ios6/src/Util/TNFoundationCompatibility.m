#import <Foundation/Foundation.h>
#import <objc/runtime.h>

// Install only missing entry points, before the collection-view constructor runs.
// Some iOS 5 Foundation releases lack the public subscript/firstObject selectors.
static void TNAddMissing(Class cls, SEL destination, SEL implementation)
{
    if (class_getInstanceMethod(cls, destination)) return;
    Method method = class_getInstanceMethod(cls, implementation);
    class_addMethod(cls, destination, method_getImplementation(method), method_getTypeEncoding(method));
}

@implementation NSArray (TNEarlierFoundation)
+ (void)load
{
    TNAddMissing(self, @selector(firstObject), @selector(s6_firstObject));
    TNAddMissing(self, @selector(objectAtIndexedSubscript:), @selector(objectAtIndex:));
}
- (id)s6_firstObject { return self.count ? [self objectAtIndex:0] : nil; }
@end

@implementation NSMutableArray (TNEarlierFoundation)
+ (void)load { TNAddMissing(self, @selector(setObject:atIndexedSubscript:), @selector(s6_setObject:atIndex:)); }
- (void)s6_setObject:(id)object atIndex:(NSUInteger)index
{
    if (index == self.count) [self addObject:object];
    else [self replaceObjectAtIndex:index withObject:object];
}
@end

@implementation NSDictionary (TNEarlierFoundation)
+ (void)load { TNAddMissing(self, @selector(objectForKeyedSubscript:), @selector(objectForKey:)); }
@end

@implementation NSMutableDictionary (TNEarlierFoundation)
+ (void)load { TNAddMissing(self, @selector(setObject:forKeyedSubscript:), @selector(s6_setObject:forKey:)); }
- (void)s6_setObject:(id)object forKey:(id<NSCopying>)key
{
    if (object) [self setObject:object forKey:key];
    else [self removeObjectForKey:key];
}
@end

NSDictionary *TNFoundationCompatibilityTest(void) {
    NSMutableArray *array=[NSMutableArray array];[array s6_setObject:@"first" atIndex:0];[array s6_setObject:@"replacement" atIndex:0];[array s6_setObject:@"second" atIndex:1];
    NSMutableDictionary *dict=[NSMutableDictionary dictionary];[dict s6_setObject:@"value" forKey:@"key"];[dict s6_setObject:nil forKey:@"key"];
    return @{@"arrayAppendReplace":@(array.count==2 && [[array objectAtIndex:0] isEqual:@"replacement"]),@"nilRemovesDictionaryValue":@(dict.count==0),@"firstObjectEmpty":@([[@[] copy] s6_firstObject]==nil),@"firstObjectValue":@([[array s6_firstObject] isEqual:@"replacement"])};
}
