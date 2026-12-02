#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "LXPageDocument.h"

@interface LXDownloader : NSObject

+ (instancetype)sharedDownloader;

- (void)loadURL:(NSURL *)url
     completion:(void(^)(LXPageDocument *document, NSError *error))completion;

- (void)submitFormAction:(NSString *)action
                  method:(NSString *)method
                  fields:(NSDictionary *)fields
                 baseURL:(NSURL *)baseURL
              completion:(void(^)(LXPageDocument *document, NSError *error))completion;

- (void)loadImageAtURL:(NSURL *)url
            completion:(void(^)(NSData *imageData, NSString *mimeType, NSError *error))completion;

- (void)cancelAll;

@end
