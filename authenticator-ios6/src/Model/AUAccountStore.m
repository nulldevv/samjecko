#import "AUAccountStore.h"
#import "AUGoogleMigration.h"
#import "AUURIParser.h"

NSString *const AUAccountStoreDidChangeNotification = @"AUAccountStoreDidChangeNotification";

@interface AUAccountStore ()
@property (nonatomic, strong) NSMutableArray<AUAccount *> *internalAccounts;
@end

@implementation AUAccountStore

+ (instancetype)sharedStore {
    static AUAccountStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[AUAccountStore alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _internalAccounts = [NSMutableArray array];
        [self loadAccounts];
    }
    return self;
}

- (NSArray<AUAccount *> *)accounts {
    return [_internalAccounts copy];
}

- (NSString *)storeFilePath {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES);
    NSString *appSupport = [paths firstObject];
    NSString *folder = [appSupport stringByAppendingPathComponent:@"Authenticator"];
    
    // Ensure directory exists
    [[NSFileManager defaultManager] createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil];
    
    return [folder stringByAppendingPathComponent:@"accounts.json"];
}

- (NSString *)documentsDirectoryPath {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    return [paths firstObject];
}

- (void)loadAccounts {
    NSString *path = [self storeFilePath];
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
        // Fallback check Documents if user restored file
        NSString *docPath = [[self documentsDirectoryPath] stringByAppendingPathComponent:@"authenticator_backup.json"];
        if ([[NSFileManager defaultManager] fileExistsAtPath:docPath]) {
            path = docPath;
        } else {
            return;
        }
    }
    
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return;
    
    NSError *error = nil;
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    if (!json || error) return;
    
    NSArray *items = nil;
    if ([json isKindOfClass:[NSDictionary class]]) {
        items = json[@"accounts"];
    } else if ([json isKindOfClass:[NSArray class]]) {
        items = json;
    }
    
    [_internalAccounts removeAllObjects];
    for (id item in items) {
        if ([item isKindOfClass:[NSDictionary class]]) {
            AUAccount *acc = [[AUAccount alloc] initWithDictionary:item];
            if (acc.secret.length > 0) {
                [_internalAccounts addObject:acc];
            }
        }
    }
}

- (void)save {
    NSMutableArray *rawList = [NSMutableArray arrayWithCapacity:_internalAccounts.count];
    for (AUAccount *acc in _internalAccounts) {
        [rawList addObject:[acc dictionaryRepresentation]];
    }
    
    NSDictionary *root = @{
        @"version": @(1),
        @"app": @"Authenticator",
        @"exported_at": @([[NSDate date] timeIntervalSince1970]),
        @"accounts": rawList
    };
    
    NSError *error = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:root options:NSJSONWritingPrettyPrinted error:&error];
    if (data && !error) {
        [data writeToFile:[self storeFilePath] atomically:YES];
    }
    
    [[NSNotificationCenter defaultCenter] postNotificationName:AUAccountStoreDidChangeNotification object:self];
}

- (void)reload {
    [self loadAccounts];
    [[NSNotificationCenter defaultCenter] postNotificationName:AUAccountStoreDidChangeNotification object:self];
}

- (void)addAccount:(AUAccount *)account {
    if (!account) return;
    [_internalAccounts addObject:account];
    [self save];
}

- (NSUInteger)addAccounts:(NSArray<AUAccount *> *)newAccounts {
    if (!newAccounts || newAccounts.count == 0) return 0;
    
    NSUInteger added = 0;
    for (AUAccount *newAcc in newAccounts) {
        // Check for duplicate secret + name
        BOOL isDuplicate = NO;
        for (AUAccount *existing in _internalAccounts) {
            if ([existing.secret isEqualToString:newAcc.secret] &&
                [existing.name isEqualToString:newAcc.name]) {
                isDuplicate = YES;
                break;
            }
        }
        if (!isDuplicate) {
            [_internalAccounts addObject:newAcc];
            added++;
        }
    }
    
    if (added > 0) {
        [self save];
    }
    return added;
}

- (void)updateAccount:(AUAccount *)account {
    for (NSUInteger i = 0; i < _internalAccounts.count; i++) {
        if ([_internalAccounts[i].uniqueId isEqualToString:account.uniqueId]) {
            _internalAccounts[i] = account;
            [self save];
            break;
        }
    }
}

- (void)removeAccountAtIndex:(NSUInteger)index {
    if (index < _internalAccounts.count) {
        [_internalAccounts removeObjectAtIndex:index];
        [self save];
    }
}

- (void)removeAccount:(AUAccount *)account {
    if (!account) return;
    [_internalAccounts removeObject:account];
    [self save];
}

- (void)moveAccountFromIndex:(NSUInteger)fromIndex toIndex:(NSUInteger)toIndex {
    if (fromIndex >= _internalAccounts.count || toIndex >= _internalAccounts.count) return;
    AUAccount *item = _internalAccounts[fromIndex];
    [_internalAccounts removeObjectAtIndex:fromIndex];
    [_internalAccounts insertObject:item atIndex:toIndex];
    [self save];
}

- (void)clearAllAccounts {
    [_internalAccounts removeAllObjects];
    [self save];
}

#pragma mark - Export Formats

- (NSString *)exportToJSONString {
    NSMutableArray *rawList = [NSMutableArray arrayWithCapacity:_internalAccounts.count];
    for (AUAccount *acc in _internalAccounts) {
        [rawList addObject:[acc dictionaryRepresentation]];
    }
    
    NSDictionary *root = @{
        @"version": @(1),
        @"app": @"Authenticator",
        @"exported_at": @([[NSDate date] timeIntervalSince1970]),
        @"accounts": rawList
    };
    
    NSData *data = [NSJSONSerialization dataWithJSONObject:root options:NSJSONWritingPrettyPrinted error:nil];
    if (data) {
        return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    }
    return @"";
}

- (NSString *)exportToURIsString {
    NSMutableString *str = [NSMutableString string];
    for (AUAccount *acc in _internalAccounts) {
        [str appendFormat:@"%@\n", [acc otpauthURLString]];
    }
    return str;
}

- (NSString *)exportToMigrationURLString {
    return [AUGoogleMigration migrationURLStringFromAccounts:_internalAccounts];
}

#pragma mark - Documents Backup & File Sharing

- (BOOL)saveAllBackupsToDocuments:(NSError **)error {
    NSString *docDir = [self documentsDirectoryPath];
    
    // 1. JSON Backup
    NSString *jsonStr = [self exportToJSONString];
    NSString *jsonPath = [docDir stringByAppendingPathComponent:@"authenticator_backup.json"];
    BOOL ok1 = [jsonStr writeToFile:jsonPath atomically:YES encoding:NSUTF8StringEncoding error:error];
    
    // 2. Google Migration Link
    NSString *migStr = [self exportToMigrationURLString];
    NSString *migPath = [docDir stringByAppendingPathComponent:@"google_migration_url.txt"];
    BOOL ok2 = [migStr writeToFile:migPath atomically:YES encoding:NSUTF8StringEncoding error:error];
    
    // 3. Raw URIs List
    NSString *uriStr = [self exportToURIsString];
    NSString *uriPath = [docDir stringByAppendingPathComponent:@"accounts_uris.txt"];
    BOOL ok3 = [uriStr writeToFile:uriPath atomically:YES encoding:NSUTF8StringEncoding error:error];
    
    return ok1 && ok2 && ok3;
}

- (NSArray<NSString *> *)availableBackupFilesInDocuments {
    NSString *docDir = [self documentsDirectoryPath];
    NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:docDir error:nil];
    NSMutableArray *result = [NSMutableArray array];
    
    for (NSString *f in files) {
        NSString *ext = [[f pathExtension] lowercaseString];
        if ([ext isEqualToString:@"json"] || [ext isEqualToString:@"txt"] || [ext isEqualToString:@"migration"]) {
            [result addObject:f];
        }
    }
    return result;
}

- (NSArray<AUAccount *> *)importFromFileInDocuments:(NSString *)fileName error:(NSError **)error {
    NSString *fullPath = [[self documentsDirectoryPath] stringByAppendingPathComponent:fileName];
    NSString *content = [NSString stringWithContentsOfFile:fullPath encoding:NSUTF8StringEncoding error:error];
    if (!content) return @[];
    return [AUURIParser parseAccountsFromText:content error:error];
}

@end
