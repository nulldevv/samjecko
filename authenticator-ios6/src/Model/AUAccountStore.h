#import <Foundation/Foundation.h>
#import "AUAccount.h"

extern NSString *const AUAccountStoreDidChangeNotification;

@interface AUAccountStore : NSObject

+ (instancetype)sharedStore;

@property (nonatomic, readonly) NSArray<AUAccount *> *accounts;

- (void)addAccount:(AUAccount *)account;
- (NSUInteger)addAccounts:(NSArray<AUAccount *> *)newAccounts; // returns number of added (excluding duplicates)
- (void)updateAccount:(AUAccount *)account;
- (void)removeAccountAtIndex:(NSUInteger)index;
- (void)removeAccount:(AUAccount *)account;
- (void)moveAccountFromIndex:(NSUInteger)fromIndex toIndex:(NSUInteger)toIndex;
- (void)clearAllAccounts;

- (void)save;
- (void)reload;

// Exporting
- (NSString *)exportToJSONString;
- (NSString *)exportToURIsString;
- (NSString *)exportToMigrationURLString;

// Documents Folder Integration (iTunes File Sharing / iFile)
- (BOOL)saveAllBackupsToDocuments:(NSError **)error;
- (NSArray<NSString *> *)availableBackupFilesInDocuments;
- (NSArray<AUAccount *> *)importFromFileInDocuments:(NSString *)fileName error:(NSError **)error;

@end
