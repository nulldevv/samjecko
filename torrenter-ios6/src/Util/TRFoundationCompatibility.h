#import <Foundation/Foundation.h>

@interface NSArray (TREarlierFoundation)
- (id)firstObject;
- (id)objectAtIndexedSubscript:(NSUInteger)index;
@end

@interface NSMutableArray (TREarlierFoundation)
- (void)setObject:(id)object atIndexedSubscript:(NSUInteger)index;
@end

@interface NSDictionary (TREarlierFoundation)
- (id)objectForKeyedSubscript:(id)key;
@end

@interface NSMutableDictionary (TREarlierFoundation)
- (void)setObject:(id)object forKeyedSubscript:(id<NSCopying>)key;
@end

NSDictionary *TRFoundationCompatibilityTest(void);
