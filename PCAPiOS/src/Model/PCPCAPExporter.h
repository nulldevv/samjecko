#import <Foundation/Foundation.h>

@interface PCPCAPExporter : NSObject

+ (NSData *)pcapDataForRecords:(NSArray *)records;
+ (NSData *)harDataForRecords:(NSArray *)records;
+ (NSData *)jsonDataForRecords:(NSArray *)records;
+ (NSString *)curlScriptForRecords:(NSArray *)records;

+ (NSString *)exportDirectory;
+ (NSString *)writeExportData:(NSData *)data extension:(NSString *)ext error:(NSError **)error;

@end
