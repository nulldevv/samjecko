#import "OGMediaCache.h"
#import <objc/runtime.h>
#import "OGCommon.h"
#import "TNUtils.h"
#import "TNEarlierUI.h"
#import "TNHTTP.h"
#import "OGAuth.h"

static char kOGImageViewURLKey;

@interface OGMediaCache ()
@property (nonatomic, strong) NSCache *memCache;
@property (nonatomic, strong) NSMutableDictionary *inFlight; // url -> NSMutableArray of blocks
@property (nonatomic, copy) NSString *cacheDir;
@end

@implementation OGMediaCache

+ (instancetype)shared
{
    static OGMediaCache *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[OGMediaCache alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    if ((self = [super init])) {
        _memCache = [[NSCache alloc] init];
        _memCache.countLimit = [TNUtils deviceIsOldGeneration] ? 45 : 140;
        _inFlight = [NSMutableDictionary dictionary];
        _cacheDir = [[TNUtils cachesPath] stringByAppendingPathComponent:@"OGMedia"];
        [[NSFileManager defaultManager] createDirectoryAtPath:_cacheDir withIntermediateDirectories:YES attributes:nil error:nil];
        TNExcludeFromBackup(_cacheDir);
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(onMemoryWarning)
                                                     name:UIApplicationDidReceiveMemoryWarningNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onMemoryWarning
{
    [self.memCache removeAllObjects];
}

- (NSString *)diskPathForURL:(NSString *)url
{
    return [self.cacheDir stringByAppendingPathComponent:[TNUtils sha1:url]];
}

// Downscale oversized images slightly on older A4/A5 devices so UI stays smooth in 256MB-512MB RAM
- (UIImage *)decodeAndNormalizeImage:(NSData *)data
{
    if (!data.length) return nil;
    UIImage *img = [UIImage imageWithData:data];
    if (!img) return nil;
    CGFloat maxDim = [TNUtils deviceIsOldGeneration] ? 720.0f : 1280.0f;
    CGSize sz = img.size;
    if (sz.width <= maxDim && sz.height <= maxDim) return img;
    CGFloat ratio = MIN(maxDim / MAX(1.0f, sz.width), maxDim / MAX(1.0f, sz.height));
    CGSize dst = CGSizeMake(floorf(sz.width * ratio), floorf(sz.height * ratio));
    UIGraphicsBeginImageContextWithOptions(dst, NO, 1.0f);
    [img drawInRect:CGRectMake(0, 0, dst.width, dst.height)];
    UIImage *scaled = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return scaled ?: img;
}

// Offline deterministic portrait illustration for Demo Mode profiles ("demo://avatar/<tag>/<initials>")
- (UIImage *)renderDemoAvatarForURL:(NSString *)urlString
{
    NSArray *parts = [[urlString substringFromIndex:14] componentsSeparatedByString:@"/"]; // after demo://avatar/
    NSString *seedStr = parts.count > 0 ? [parts objectAtIndex:0] : @"1";
    NSString *initials = parts.count > 1 ? [parts objectAtIndex:1] : @"OG";
    uint32_t seed = (uint32_t)[seedStr integerValue];

    static const uint32_t topColors[] = { 0x3D2E14, 0x262B38, 0x3B232B, 0x1D332B, 0x33273D, 0x3B2F1E };
    static const uint32_t botColors[] = { 0x171410, 0x12151C, 0x1B1115, 0x0F1916, 0x18131E, 0x161411 };
    static const uint32_t accColors[] = { 0xFFB300, 0xFFC845, 0xFF9800, 0xF5B041, 0xE6A100, 0xFFD166 };
    uint32_t idx = seed % 6;

    CGSize sz = CGSizeMake(240, 240);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 1.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();

    uint32_t tc = topColors[idx], bc = botColors[idx], ac = accColors[idx];
    CGFloat comps[8] = {
        ((tc >> 16) & 0xFF)/255.0f, ((tc >> 8) & 0xFF)/255.0f, (tc & 0xFF)/255.0f, 1.0f,
        ((bc >> 16) & 0xFF)/255.0f, ((bc >> 8) & 0xFF)/255.0f, (bc & 0xFF)/255.0f, 1.0f
    };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointZero, CGPointMake(0, sz.height), 0);
    CGGradientRelease(grad);

    // Subtle geometric silhouette + amber ring
    CGFloat ar = ((ac >> 16) & 0xFF)/255.0f, ag = ((ac >> 8) & 0xFF)/255.0f, ab = (ac & 0xFF)/255.0f;
    CGContextSetRGBFillColor(ctx, ar, ag, ab, 0.12f);
    CGContextFillEllipseInRect(ctx, CGRectMake(30, 26, 180, 180));

    CGContextSetRGBFillColor(ctx, ar, ag, ab, 0.25f);
    CGContextFillEllipseInRect(ctx, CGRectMake(86, 62, 68, 68));
    CGContextFillEllipseInRect(ctx, CGRectMake(54, 146, 132, 94));

    CGContextSetRGBStrokeColor(ctx, ar, ag, ab, 0.55f);
    CGContextSetLineWidth(ctx, 2.0f);
    CGContextStrokeEllipseInRect(ctx, CGRectMake(32, 28, 176, 176));

    // Monogram badge
    CGContextSetRGBFillColor(ctx, ar, ag, ab, 0.90f);
    UIFont *font = [UIFont boldSystemFontOfSize:44.0f];
    CGSize tsz = [initials sizeWithFont:font];
    [initials drawAtPoint:CGPointMake((sz.width - tsz.width) * 0.5f, 76.0f) withFont:font];

    CGColorSpaceRelease(cs);
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}

- (void)loadImageForURL:(NSString *)urlString completion:(void (^)(UIImage *image))completion
{
    if (!urlString.length) {
        if (completion) OGMain(^{ completion(nil); });
        return;
    }

    UIImage *mem = [self.memCache objectForKey:urlString];
    if (mem) {
        if (completion) OGMain(^{ completion(mem); });
        return;
    }

    if ([urlString hasPrefix:@"demo://avatar/"]) {
        UIImage *demoImg = [self renderDemoAvatarForURL:urlString];
        if (demoImg) [self.memCache setObject:demoImg forKey:urlString];
        if (completion) OGMain(^{ completion(demoImg); });
        return;
    }

    NSString *diskPath = [self diskPathForURL:urlString];
    NSData *diskData = [NSData dataWithContentsOfFile:diskPath];
    if (diskData.length > 0) {
        UIImage *img = [self decodeAndNormalizeImage:diskData];
        if (img) {
            [self.memCache setObject:img forKey:urlString];
            if (completion) OGMain(^{ completion(img); });
            return;
        }
    }

    NSMutableArray *waiters = [self.inFlight objectForKey:urlString];
    if (waiters) {
        if (completion) [waiters addObject:[completion copy]];
        return;
    }
    waiters = [NSMutableArray array];
    if (completion) [waiters addObject:[completion copy]];
    [self.inFlight setObject:waiters forKey:urlString];

    // Request JPEG/PNG specifically so iOS 5-10 UIImage decodes cleanly instead of receiving WebP
    NSArray *headers = @[
        @[@"user-agent", [[OGAuth shared] currentUserAgent]],
        @[@"accept", @"image/jpeg,image/png,*/*;q=0.8"],
        @[@"accept-language", @"en-US,en;q=0.9"]
    ];

    [TNHTTP request:@"GET"
                url:urlString
 orderedHeaderPairs:headers
               body:nil
           gzipOnly:NO
    followRedirects:YES
            retries:1
         completion:^(NSInteger status, NSData *body, NSDictionary *respHeaders, NSError *error) {
             UIImage *img = nil;
             if (!error && status >= 200 && status < 300 && body.length > 0) {
                 img = [self decodeAndNormalizeImage:body];
                 if (img) {
                     [self.memCache setObject:img forKey:urlString];
                     [body writeToFile:diskPath atomically:YES];
                 }
             }
             NSArray *blocks = [[self.inFlight objectForKey:urlString] copy];
             [self.inFlight removeObjectForKey:urlString];
             for (void (^cb)(UIImage *) in blocks) {
                 cb(img);
             }
         }];
}

- (void)setImageForImageView:(UIImageView *)imageView url:(NSString *)urlString placeholder:(UIImage *)placeholder
{
    if (!imageView) return;
    objc_setAssociatedObject(imageView, &kOGImageViewURLKey, urlString, OBJC_ASSOCIATION_COPY_NONATOMIC);
    imageView.image = placeholder;
    if (!urlString.length) return;

    __weak UIImageView *weakView = imageView;
    [self loadImageForURL:urlString completion:^(UIImage *image) {
        UIImageView *iv = weakView;
        if (!iv) return;
        NSString *currentURL = objc_getAssociatedObject(iv, &kOGImageViewURLKey);
        if (currentURL && [currentURL isEqualToString:urlString] && image) {
            iv.image = image;
        }
    }];
}

- (unsigned long long)diskCacheSizeBytes
{
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm contentsOfDirectoryAtPath:self.cacheDir error:nil];
    unsigned long long total = 0;
    for (NSString *name in files) {
        NSString *p = [self.cacheDir stringByAppendingPathComponent:name];
        NSDictionary *attrs = [fm attributesOfItemAtPath:p error:nil];
        total += [attrs fileSize];
    }
    return total;
}

- (void)clearCache
{
    [self.memCache removeAllObjects];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm contentsOfDirectoryAtPath:self.cacheDir error:nil];
    for (NSString *name in files) {
        [fm removeItemAtPath:[self.cacheDir stringByAppendingPathComponent:name] error:nil];
    }
}

@end
