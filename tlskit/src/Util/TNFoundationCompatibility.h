#import <Foundation/Foundation.h>

// These selectors are implemented by TNFoundationCompatibility.m on iOS 5.
// Redeclarations make the backported API visible to availability checking.
@interface NSArray (TNEarlierFoundation)
- (id)firstObject;
- (id)objectAtIndexedSubscript:(NSUInteger)index;
@end
@interface NSMutableArray (TNEarlierFoundation)
- (void)setObject:(id)object atIndexedSubscript:(NSUInteger)index;
@end
@interface NSDictionary (TNEarlierFoundation)
- (id)objectForKeyedSubscript:(id)key;
@end
@interface NSMutableDictionary (TNEarlierFoundation)
- (void)setObject:(id)object forKeyedSubscript:(id<NSCopying>)key;
@end

NSDictionary *TNFoundationCompatibilityTest(void);
