#import <Foundation/Foundation.h>

// These selectors are implemented by GFFoundationCompatibility.m on iOS 5.
// Redeclarations make the backported API visible to availability checking.
@interface NSArray (GFEarlierFoundation)
- (id)firstObject;
- (id)objectAtIndexedSubscript:(NSUInteger)index;
@end
@interface NSMutableArray (GFEarlierFoundation)
- (void)setObject:(id)object atIndexedSubscript:(NSUInteger)index;
@end
@interface NSDictionary (GFEarlierFoundation)
- (id)objectForKeyedSubscript:(id)key;
@end
@interface NSMutableDictionary (GFEarlierFoundation)
- (void)setObject:(id)object forKeyedSubscript:(id<NSCopying>)key;
@end

NSDictionary *GFFoundationCompatibilityTest(void);
