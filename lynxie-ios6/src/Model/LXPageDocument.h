#import <Foundation/Foundation.h>
#import "LXLink.h"

@interface LXPageDocument : NSObject

@property (nonatomic, strong) NSURL *url;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *cleanHTML;
@property (nonatomic, copy) NSString *rawHTML;
@property (nonatomic, copy) NSString *embeddedCSS;
@property (nonatomic, copy) NSString *plainText;
@property (nonatomic, strong) NSArray *links; // LXLink

@property (nonatomic, assign) NSInteger statusCode;
@property (nonatomic, assign) NSUInteger downloadedBytes;
@property (nonatomic, assign) NSUInteger originalBytes;
@property (nonatomic, assign) NSTimeInterval loadDuration;
@property (nonatomic, strong) NSDate *timestamp;

@property (nonatomic, assign) BOOL isOffline;
@property (nonatomic, copy) NSString *offlineID;

- (NSString *)formattedDataSavings;
- (NSString *)summaryBadge;
- (NSString *)renderedHTMLWithCSS:(NSString *)cssString bodyClass:(NSString *)bodyClass;

@end
