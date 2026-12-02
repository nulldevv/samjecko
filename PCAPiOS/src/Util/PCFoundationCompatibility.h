#import <Foundation/Foundation.h>

// These selectors are implemented by PCFoundationCompatibility.m on iOS 5.
// Redeclarations make the backported API visible to availability checking.
@interface NSArray (PCEarlierFoundation)
- (id)firstObject;
- (id)objectAtIndexedSubscript:(NSUInteger)index;
@end
@interface NSMutableArray (PCEarlierFoundation)
- (void)setObject:(id)object atIndexedSubscript:(NSUInteger)index;
@end
@interface NSDictionary (PCEarlierFoundation)
- (id)objectForKeyedSubscript:(id)key;
@end
@interface NSMutableDictionary (PCEarlierFoundation)
- (void)setObject:(id)object forKeyedSubscript:(id<NSCopying>)key;
@end

NSDictionary *PCFoundationCompatibilityTest(void);
