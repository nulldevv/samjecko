#import <Foundation/Foundation.h>

@interface LXLink : NSObject

@property (nonatomic, assign) NSUInteger index;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *rawHref;
@property (nonatomic, strong) NSURL *url;

+ (instancetype)linkWithIndex:(NSUInteger)index title:(NSString *)title rawHref:(NSString *)rawHref baseURL:(NSURL *)baseURL;

@end
