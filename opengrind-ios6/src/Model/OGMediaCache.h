#import <UIKit/UIKit.h>

@interface OGMediaCache : NSObject

+ (instancetype)shared;

- (void)loadImageForURL:(NSString *)urlString completion:(void (^)(UIImage *image))completion;
- (void)setImageForImageView:(UIImageView *)imageView url:(NSString *)urlString placeholder:(UIImage *)placeholder;

- (unsigned long long)diskCacheSizeBytes;
- (void)clearCache;

@end
