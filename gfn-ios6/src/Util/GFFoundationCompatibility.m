#import <Foundation/Foundation.h>
#import <objc/runtime.h>

// Install only missing entry points, before the collection-view constructor runs.
// Some iOS 5 Foundation releases lack the public subscript/firstObject selectors.
static void GFAddMissing(Class cls, SEL destination, SEL implementation)
{
    if (class_getInstanceMethod(cls, destination)) return;
    Method method = class_getInstanceMethod(cls, implementation);
    class_addMethod(cls, destination, method_getImplementation(method), method_getTypeEncoding(method));
}

@implementation NSArray (GFEarlierFoundation)
+ (void)load
{
    GFAddMissing(self, @selector(firstObject), @selector(gf_firstObject));
    GFAddMissing(self, @selector(objectAtIndexedSubscript:), @selector(objectAtIndex:));
}
- (id)gf_firstObject { return self.count ? [self objectAtIndex:0] : nil; }
@end

@implementation NSMutableArray (GFEarlierFoundation)
+ (void)load { GFAddMissing(self, @selector(setObject:atIndexedSubscript:), @selector(gf_setObject:atIndex:)); }
- (void)gf_setObject:(id)object atIndex:(NSUInteger)index
{
    if (index == self.count) [self addObject:object];
    else [self replaceObjectAtIndex:index withObject:object];
}
@end

@implementation NSDictionary (GFEarlierFoundation)
+ (void)load { GFAddMissing(self, @selector(objectForKeyedSubscript:), @selector(objectForKey:)); }
@end

@implementation NSMutableDictionary (GFEarlierFoundation)
+ (void)load { GFAddMissing(self, @selector(setObject:forKeyedSubscript:), @selector(gf_setObject:forKey:)); }
- (void)gf_setObject:(id)object forKey:(id<NSCopying>)key
{
    if (object) [self setObject:object forKey:key];
    else [self removeObjectForKey:key];
}
@end

NSDictionary *GFFoundationCompatibilityTest(void) {
    NSMutableArray *array=[NSMutableArray array];[array gf_setObject:@"first" atIndex:0];[array gf_setObject:@"replacement" atIndex:0];[array gf_setObject:@"second" atIndex:1];
    NSMutableDictionary *dict=[NSMutableDictionary dictionary];[dict gf_setObject:@"value" forKey:@"key"];[dict gf_setObject:nil forKey:@"key"];
    return @{@"arrayAppendReplace":@(array.count==2 && [[array objectAtIndex:0] isEqual:@"replacement"]),@"nilRemovesDictionaryValue":@(dict.count==0),@"firstObjectEmpty":@([[@[] copy] gf_firstObject]==nil),@"firstObjectValue":@([[array gf_firstObject] isEqual:@"replacement"])};
}
