#import "LXDownloader.h"
#import "LXHTMLParser.h"
#import "LXSettings.h"
#import "LXCommon.h"
#import "NKNet.h"

@interface LXDownloader () {
    dispatch_queue_t _networkQueue;
}
@end

@implementation LXDownloader

+ (instancetype)sharedDownloader
{
    static LXDownloader *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LXDownloader alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _networkQueue = dispatch_queue_create("com.ios6.lynxie.network", DISPATCH_QUEUE_CONCURRENT);
    }
    return self;
}

- (void)loadURL:(NSURL *)url
     completion:(void(^)(LXPageDocument *document, NSError *error))completion
{
    if (!url) {
        if (completion) {
            LXMain(^{
                completion(nil, [NSError errorWithDomain:@"Lynxie" code:-1 userInfo:@{NSLocalizedDescriptionKey:@"Invalid URL"}]);
            });
        }
        return;
    }

    dispatch_async(_networkQueue, ^{
        CFAbsoluteTime start = CFAbsoluteTimeGetCurrent();
        LXSettings *settings = [LXSettings sharedSettings];

        NSMutableDictionary *headers = [NSMutableDictionary dictionary];
        headers[@"User-Agent"] = [settings userAgentString];
        headers[@"Accept"] = @"text/html,application/xhtml+xml,text/plain;q=0.9,*/*;q=0.1";
        headers[@"Accept-Language"] = @"en-US,en;q=0.9,cs;q=0.8";

        NKResponse *resp = NKGet(url.absoluteString, headers);
        CFAbsoluteTime duration = CFAbsoluteTimeGetCurrent() - start;

        if (resp.error) {
            LXLog(@"Download error for %@: %@", url, resp.error);
            if (completion) {
                LXMain(^{
                    completion(nil, resp.error);
                });
            }
            return;
        }

        NSString *html = resp.text;
        if (!html && resp.body.length > 0) {
            // Try fallback encodings (Windows-1250, ISO-8859-1)
            html = [[NSString alloc] initWithData:resp.body encoding:NSISOLatin1StringEncoding];
            if (!html) {
                html = [[NSString alloc] initWithData:resp.body encoding:NSWindowsCP1250StringEncoding];
            }
        }

        NSURL *finalURL = resp.finalURL ?: url;
        LXPageDocument *doc = [LXHTMLParser parseHTML:html baseURL:finalURL settings:settings];
        doc.statusCode = resp.status;
        doc.loadDuration = duration;

        // Approximate compressed wire bytes from content-length if available, else body size * 0.3 for typical gzip
        NSUInteger originalBytes = resp.body.length;
        NSUInteger wireBytes = originalBytes;
        NSString *cl = resp.headers[@"content-length"];
        if (cl.length > 0) {
            NSInteger len = [cl integerValue];
            if (len > 0) wireBytes = (NSUInteger)len;
        } else if (originalBytes > 1024) {
            // Estimate wire gzip if server chunked transfer
            wireBytes = (NSUInteger)(originalBytes * 0.35);
        }

        doc.originalBytes = originalBytes;
        doc.downloadedBytes = wireBytes;

        if (completion) {
            LXMain(^{
                completion(doc, nil);
            });
        }
    });
}

- (void)submitFormAction:(NSString *)action
                  method:(NSString *)method
                  fields:(NSDictionary *)fields
                 baseURL:(NSURL *)baseURL
              completion:(void(^)(LXPageDocument *document, NSError *error))completion
{
    NSURL *targetURL = [[NSURL URLWithString:action relativeToURL:baseURL] absoluteURL];
    if (!targetURL) {
        if (completion) {
            LXMain(^{
                completion(nil, [NSError errorWithDomain:@"Lynxie" code:-1 userInfo:@{NSLocalizedDescriptionKey:@"Invalid form action URL"}]);
            });
        }
        return;
    }

    dispatch_async(_networkQueue, ^{
        CFAbsoluteTime start = CFAbsoluteTimeGetCurrent();
        LXSettings *settings = [LXSettings sharedSettings];

        NSMutableDictionary *headers = [NSMutableDictionary dictionary];
        headers[@"User-Agent"] = [settings userAgentString];
        headers[@"Accept"] = @"text/html,application/xhtml+xml,text/plain;q=0.9,*/*;q=0.1";

        NKResponse *resp = nil;
        NSString *m = [method uppercaseString] ?: @"GET";

        if ([m isEqualToString:@"POST"]) {
            resp = NKPostForm(targetURL.absoluteString, headers, fields);
        } else {
            // GET form: append query params
            NSString *query = NKFormEncode(fields);
            NSString *dest = targetURL.absoluteString;
            if ([dest rangeOfString:@"?"].location != NSNotFound) {
                dest = [dest stringByAppendingFormat:@"&%@", query];
            } else {
                dest = [dest stringByAppendingFormat:@"?%@", query];
            }
            resp = NKGet(dest, headers);
        }

        CFAbsoluteTime duration = CFAbsoluteTimeGetCurrent() - start;

        if (resp.error) {
            if (completion) {
                LXMain(^{
                    completion(nil, resp.error);
                });
            }
            return;
        }

        NSString *html = resp.text;
        NSURL *finalURL = resp.finalURL ?: targetURL;
        LXPageDocument *doc = [LXHTMLParser parseHTML:html baseURL:finalURL settings:settings];
        doc.statusCode = resp.status;
        doc.loadDuration = duration;
        doc.originalBytes = resp.body.length;
        doc.downloadedBytes = resp.body.length;

        if (completion) {
            LXMain(^{
                completion(doc, nil);
            });
        }
    });
}

- (void)loadImageAtURL:(NSURL *)url
            completion:(void(^)(NSData *imageData, NSString *mimeType, NSError *error))completion
{
    if (!url) {
        if (completion) {
            LXMain(^{
                completion(nil, nil, [NSError errorWithDomain:@"Lynxie" code:-1 userInfo:@{NSLocalizedDescriptionKey:@"Invalid image URL"}]);
            });
        }
        return;
    }

    dispatch_async(_networkQueue, ^{
        LXSettings *settings = [LXSettings sharedSettings];
        NSMutableDictionary *headers = [NSMutableDictionary dictionary];
        headers[@"User-Agent"] = [settings userAgentString];
        headers[@"Accept"] = @"image/png,image/jpeg,image/gif;q=0.9,*/*;q=0.5";

        NKResponse *resp = NKGet(url.absoluteString, headers);
        if (resp.error) {
            if (completion) {
                LXMain(^{
                    completion(nil, nil, resp.error);
                });
            }
            return;
        }

        NSString *mime = resp.headers[@"content-type"] ?: @"image/jpeg";
        if (completion) {
            LXMain(^{
                completion(resp.body, mime, nil);
            });
        }
    });
}

- (void)cancelAll
{
    // No-op for now as requests are quick
}

@end
