#import <Foundation/Foundation.h>
#import "AUAccount.h"

@interface AUGoogleMigration : NSObject

// Checks if a URL string is an otpauth-migration URL
+ (BOOL)isMigrationURLString:(NSString *)urlString;

// Decodes otpauth-migration://offline?data=... into an array of AUAccount objects
+ (NSArray<AUAccount *> *)accountsFromMigrationURLString:(NSString *)urlString error:(NSError **)error;

// Decodes raw protobuf payload data into an array of AUAccount objects
+ (NSArray<AUAccount *> *)accountsFromPayloadData:(NSData *)payloadData error:(NSError **)error;

// Serializes an array of AUAccount objects into raw protobuf payload data
+ (NSData *)payloadDataFromAccounts:(NSArray<AUAccount *> *)accounts;

// Generates the full otpauth-migration://offline?data=... URL string
+ (NSString *)migrationURLStringFromAccounts:(NSArray<AUAccount *> *)accounts;

@end
