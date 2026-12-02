#import <Foundation/Foundation.h>
#import <objc/runtime.h>

// Install only missing entry points, before UIKit / collection constructors run.
// Some iOS 5 Foundation releases lack the public subscript/firstObject selectors.
static void PCAddMissing(Class cls, SEL destination, SEL implementation)
{
    if (class_getInstanceMethod(cls, destination)) return;
    Method method = class_getInstanceMethod(cls, implementation);
    class_addMethod(cls, destination, method_getImplementation(method), method_getTypeEncoding(method));
}

@implementation NSArray (PCEarlierFoundation)
+ (void)load
{
    PCAddMissing(self, @selector(firstObject), @selector(pc_firstObject));
    PCAddMissing(self, @selector(objectAtIndexedSubscript:), @selector(objectAtIndex:));
}
- (id)pc_firstObject { return self.count ? [self objectAtIndex:0] : nil; }
@end

@implementation NSMutableArray (PCEarlierFoundation)
+ (void)load { PCAddMissing(self, @selector(setObject:atIndexedSubscript:), @selector(pc_setObject:atIndex:)); }
- (void)pc_setObject:(id)object atIndex:(NSUInteger)index
{
    if (index == self.count) [self addObject:object];
    else [self replaceObjectAtIndex:index withObject:object];
}
@end

@implementation NSDictionary (PCEarlierFoundation)
+ (void)load { PCAddMissing(self, @selector(objectForKeyedSubscript:), @selector(objectForKey:)); }
@end

@implementation NSMutableDictionary (PCEarlierFoundation)
+ (void)load { PCAddMissing(self, @selector(setObject:forKeyedSubscript:), @selector(pc_setObject:forKey:)); }
- (void)pc_setObject:(id)object forKey:(id<NSCopying>)key
{
    if (object) [self setObject:object forKey:key];
    else [self removeObjectForKey:key];
}
@end

NSDictionary *PCFoundationCompatibilityTest(void)
{
    NSMutableArray *array = [NSMutableArray array];
    [array pc_setObject:@"first" atIndex:0];
    [array pc_setObject:@"replacement" atIndex:0];
    [array pc_setObject:@"second" atIndex:1];
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    [dict pc_setObject:@"value" forKey:@"key"];
    [dict pc_setObject:nil forKey:@"key"];
    return @{
        @"arrayAppendReplace": @(array.count == 2 && [[array objectAtIndex:0] isEqual:@"replacement"]),
        @"nilRemovesDictionaryValue": @(dict.count == 0),
        @"firstObjectEmpty": @([[@[] copy] pc_firstObject] == nil),
        @"firstObjectValue": @([[array pc_firstObject] isEqual:@"replacement"])
    };
}
