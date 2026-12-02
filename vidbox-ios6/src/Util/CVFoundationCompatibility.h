#import <Foundation/Foundation.h>

// These selectors are supplied by CVFoundationCompatibility.m when Foundation
// lacks them. Declare our backport's real minimum, rather than the SDK's iOS 6
// minimum for Apple's implementations.
@interface NSArray (CVEarlierFoundationDeclarations)
- (id)objectAtIndexedSubscript:(NSUInteger)index __attribute__((availability(ios,introduced=5.0)));
@end
@interface NSMutableArray (CVEarlierFoundationDeclarations)
- (void)setObject:(id)object atIndexedSubscript:(NSUInteger)index __attribute__((availability(ios,introduced=5.0)));
@end
@interface NSDictionary (CVEarlierFoundationDeclarations)
- (id)objectForKeyedSubscript:(id)key __attribute__((availability(ios,introduced=5.0)));
@end
@interface NSMutableDictionary (CVEarlierFoundationDeclarations)
- (void)setObject:(id)object forKeyedSubscript:(id<NSCopying>)key __attribute__((availability(ios,introduced=5.0)));
@end
NSDictionary *CVFoundationCompatibilityTest(void);

void CVInstallFoundationCompatibility(void);
