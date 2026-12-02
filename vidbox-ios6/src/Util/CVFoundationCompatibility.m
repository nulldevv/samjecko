#import "CVFoundationCompatibility.h"
#import <objc/runtime.h>

// Install only missing entry points, before any client code uses subscripts.
// Some iOS 5 Foundation releases lack the public subscript/firstObject selectors.
static void CVAddMissing(Class cls, SEL destination, SEL implementation)
{
    if (class_getInstanceMethod(cls, destination)) return;
    Method method = class_getInstanceMethod(cls, implementation);
    if (!method) return;
    class_addMethod(cls, destination, method_getImplementation(method), method_getTypeEncoding(method));
}

@implementation NSArray (CVEarlierFoundation)
- (id)cv_objectAtIndex:(NSUInteger)index { return [self objectAtIndex:index]; }
- (id)cv_firstObject { return self.count ? [self objectAtIndex:0] : nil; }
@end

@implementation NSMutableArray (CVEarlierFoundation)
- (void)cv_setObject:(id)object atIndex:(NSUInteger)index
{
    if (index == self.count) [self addObject:object];
    else [self replaceObjectAtIndex:index withObject:object];
}
@end

@implementation NSDictionary (CVEarlierFoundation)
- (id)cv_objectForKey:(id)key { return [self objectForKey:key]; }
@end

@implementation NSMutableDictionary (CVEarlierFoundation)
- (void)cv_setObject:(id)object forKey:(id<NSCopying>)key
{
    if (object) [self setObject:object forKey:key];
    else [self removeObjectForKey:key];
}
@end

// Foundation's abstract collection classes need not implement their primitives.
// Use our concrete forwarding methods, after Foundation has initialized.
void CVInstallFoundationCompatibility(void) {
    CVAddMissing([NSArray class],@selector(firstObject),@selector(cv_firstObject));
    CVAddMissing([NSArray class],@selector(objectAtIndexedSubscript:),@selector(cv_objectAtIndex:));
    CVAddMissing([NSMutableArray class],@selector(setObject:atIndexedSubscript:),@selector(cv_setObject:atIndex:));
    CVAddMissing([NSDictionary class],@selector(objectForKeyedSubscript:),@selector(cv_objectForKey:));
    CVAddMissing([NSMutableDictionary class],@selector(setObject:forKeyedSubscript:),@selector(cv_setObject:forKey:));
}

NSDictionary *CVFoundationCompatibilityTest(void) {
    NSMutableArray *array=[NSMutableArray array];[array cv_setObject:@"first" atIndex:0];[array cv_setObject:@"replacement" atIndex:0];[array cv_setObject:@"second" atIndex:1];
    NSMutableDictionary *dict=[NSMutableDictionary dictionary];[dict cv_setObject:@"value" forKey:@"key"];[dict cv_setObject:nil forKey:@"key"];
    return @{@"arrayAppendReplace":@(array.count==2 && [[array objectAtIndex:0] isEqual:@"replacement"]),@"nilRemovesDictionaryValue":@(dict.count==0),@"firstObjectEmpty":@([[@[] copy] cv_firstObject]==nil),@"firstObjectValue":@([[array cv_firstObject] isEqual:@"replacement"])};
}
