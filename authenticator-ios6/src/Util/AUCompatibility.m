#import "AUCompatibility.h"
#import <objc/runtime.h>
#import <objc/message.h>

@implementation NSArray (AUEarlierFoundation)
- (id)firstObject {
    return self.count > 0 ? [self objectAtIndex:0] : nil;
}
- (id)objectAtIndexedSubscript:(NSUInteger)index {
    return [self objectAtIndex:index];
}
@end

@implementation NSMutableArray (AUEarlierFoundation)
- (void)setObject:(id)object atIndexedSubscript:(NSUInteger)index {
    [self replaceObjectAtIndex:index withObject:object];
}
@end

@implementation NSDictionary (AUEarlierFoundation)
- (id)objectForKeyedSubscript:(id)key {
    return [self objectForKey:key];
}
@end

@implementation NSMutableDictionary (AUEarlierFoundation)
- (void)setObject:(id)object forKeyedSubscript:(id<NSCopying>)key {
    [self setObject:object forKey:key];
}
@end

BOOL AUIsIOS7OrLater(void) {
    static BOOL sIsIOS7 = NO;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sIsIOS7 = ([[[UIDevice currentDevice] systemVersion] floatValue] >= 7.0f);
    });
    return sIsIOS7;
}

BOOL AUIsIOS6OrLater(void) {
    static BOOL sIsIOS6 = NO;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sIsIOS6 = ([[[UIDevice currentDevice] systemVersion] floatValue] >= 6.0f);
    });
    return sIsIOS6;
}

void AUDisableExtendedLayout(UIViewController *vc) {
    if ([vc respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        // UIRectEdgeNone = 0
        ((void (*)(id, SEL, NSUInteger))objc_msgSend)(vc, @selector(setEdgesForExtendedLayout:), 0);
    }
    if ([vc respondsToSelector:@selector(setAutomaticallyAdjustsScrollViewInsets:)]) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(vc, @selector(setAutomaticallyAdjustsScrollViewInsets:), NO);
    }
}

CGSize AUStringSize(NSString *str, UIFont *font) {
    if (!str || str.length == 0 || !font) return CGSizeZero;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return [str sizeWithFont:font];
#pragma clang diagnostic pop
}

CGSize AUStringSizeConstrained(NSString *str, UIFont *font, CGSize maxSize, NSLineBreakMode lineBreakMode) {
    if (!str || str.length == 0 || !font) return CGSizeZero;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return [str sizeWithFont:font constrainedToSize:maxSize lineBreakMode:(UILineBreakMode)lineBreakMode];
#pragma clang diagnostic pop
}

void AUShowActionSheet(UIActionSheet *sheet, UIView *view, UIBarButtonItem *barButtonItem, CGRect fromRect) {
    if (!sheet) return;
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
        if (barButtonItem) {
            [sheet showFromBarButtonItem:barButtonItem animated:YES];
        } else if (!CGRectIsEmpty(fromRect)) {
            [sheet showFromRect:fromRect inView:view animated:YES];
        } else {
            CGRect centerRect = CGRectMake(CGRectGetMidX(view.bounds) - 1, CGRectGetMidY(view.bounds) - 1, 2, 2);
            [sheet showFromRect:centerRect inView:view animated:YES];
        }
    } else {
        [sheet showInView:view];
    }
}
