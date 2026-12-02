#import "S6OfflineStore.h"
#import "S6Settings.h"
#import "S6Utils.h"
#import "S6Crypto.h"
#import "S6Keychain.h"
#import "S6Models.h"
#import "S6PlaybackEngine.h"
#import "S6AudioFile.h"
#import "S6Common.h"

NSString * const S6DownloadsDidChangeNotification = @"S6DownloadsDidChange";
@implementation S6OfflineStore
+ (NSString *)accountID { return [NSThread currentThread].threadDictionary[@"S6OfflineAccount"] ?: [S6Utils sha1:[S6Settings username] ?: @"logged-out"]; }
+ (NSString *)canonicalKey:(id)object {
    if([object isKindOfClass:[NSDictionary class]]){NSMutableArray *a=[NSMutableArray array];for(NSString *k in [[object allKeys] sortedArrayUsingSelector:@selector(compare:)])[a addObject:[NSString stringWithFormat:@"%@:%@",[self canonicalKey:k],[self canonicalKey:[object objectForKey:k]]]];return [NSString stringWithFormat:@"{%@}",[a componentsJoinedByString:@","]];}
    if([object isKindOfClass:[NSArray class]]){NSMutableArray *a=[NSMutableArray array];for(id v in object)[a addObject:[self canonicalKey:v]];return [NSString stringWithFormat:@"[%@]",[a componentsJoinedByString:@","]];}
    NSData *d=[S6Utils JSONDataFromObject:@[object ?: [NSNull null]]];return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] ?: @"null";
}
+ (void)cacheData:(NSData *)data key:(NSString *)key account:(NSString *)account {
    @synchronized(self) {
        if(![account isEqual:[self accountID]])return;
        [NSThread currentThread].threadDictionary[@"S6OfflineAccount"]=account;
        @try {[self cacheData:data key:key];}
        @finally {[[NSThread currentThread].threadDictionary removeObjectForKey:@"S6OfflineAccount"];}
    }
}
+ (BOOL)saveItem:(S6PlaybackItem *)item account:(NSString *)account error:(NSError **)error {
    @synchronized(self) {
        if(![account isEqual:[self accountID]])return NO;
        [NSThread currentThread].threadDictionary[@"S6OfflineAccount"]=account;
        @try { return [self saveItem:item error:error]; }
        @finally { [[NSThread currentThread].threadDictionary removeObjectForKey:@"S6OfflineAccount"]; }
    }
}
+ (NSString *)artworkKey:(NSString *)url { NSString *last=[[NSURL URLWithString:url] lastPathComponent];return last.length==40?[last substringFromIndex:8]:[S6Utils sha1:url]; }
+ (void)pinArtwork:(NSData *)data url:(NSString *)url { if(!data.length || !url.length)return;@synchronized(self){[data writeToFile:[self path:[@"art-" stringByAppendingString:[self artworkKey:url]]] atomically:YES];} }
+ (NSData *)artwork:(NSString *)url { if(!url.length)return nil;@synchronized(self){return [NSData dataWithContentsOfFile:[self path:[@"art-" stringByAppendingString:[self artworkKey:url]]]];} }
+ (NSString *)root {
    NSString *support = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    NSString *root = [[support stringByAppendingPathComponent:@"SixifyOffline"] stringByAppendingPathComponent:[self accountID]];
    [[NSFileManager defaultManager] createDirectoryAtPath:root withIntermediateDirectories:YES attributes:nil error:NULL];
    S6ExcludeFromBackup(root);
    return root;
}
+ (NSString *)path:(NSString *)key { return [[self root] stringByAppendingPathComponent:key]; }
+ (void)changed { S6Main(^{ [[NSNotificationCenter defaultCenter] postNotificationName:S6DownloadsDidChangeNotification object:nil]; }); }
+ (NSMutableDictionary *)index {
    return [[NSDictionary dictionaryWithContentsOfFile:[self path:@"downloads.plist"]] mutableCopy] ?: [NSMutableDictionary dictionary];
}
+ (NSData *)cachedData:(NSString *)key { @synchronized(self) { return [NSData dataWithContentsOfFile:[self path:[([key hasPrefix:@"lyrics:"] ? @"lyrics-" : @"page-") stringByAppendingString:[S6Utils sha1:key]]]]; } }
+ (void)cacheData:(NSData *)data key:(NSString *)key {
    if (!data.length || data.length > 8*1024*1024 || ![S6Settings hasAccount]) return;
    @synchronized(self) {
        NSString *root=[self root];
        [data writeToFile:[root stringByAppendingPathComponent:[([key hasPrefix:@"lyrics:"] ? @"lyrics-" : @"page-") stringByAppendingString:[S6Utils sha1:key]]] atomically:YES];
        // Bound browsing data separately; downloaded audio and its metadata are never evicted here.
        NSFileManager *fm = [NSFileManager defaultManager]; NSMutableArray *pages = [NSMutableArray array]; unsigned long long total = 0;
        for (NSString *name in [fm contentsOfDirectoryAtPath:root error:NULL]) if ([name hasPrefix:@"page-"]) {
            NSString *p = [root stringByAppendingPathComponent:name]; NSDictionary *a = [fm attributesOfItemAtPath:p error:NULL]; total += [a fileSize];
            [pages addObject:@[p, [a fileModificationDate] ?: [NSDate distantPast], @([a fileSize])]];
        }
        if (total > 64*1024*1024) {
            [pages sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) { return [a[1] compare:b[1]]; }];
            for (NSArray *p in pages) { if (total <= 48*1024*1024) break; [fm removeItemAtPath:p[0] error:NULL]; total -= [p[2] unsignedLongLongValue]; }
        }
    }
}
+ (NSArray *)downloads { @synchronized(self) { return [[[self index] allValues] sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"date"] compare:b[@"date"]]; }]; } }
+ (NSDictionary *)downloadForURI:(NSString *)uri { if(!uri.length) return nil; @synchronized(self) { return [self index][uri]; } }
+ (NSData *)localKey:(BOOL)create {
    NSString *name = [@"offline.key." stringByAppendingString:[self accountID]];
    NSData *key = [S6Utils base64Decode:[S6Keychain stringForKey:name] ?: @""];
    if (key.length != 32 && create) { key = [S6Crypto randomBytes:32]; [S6Keychain setString:[S6Utils base64Encode:key] forKey:name]; }
    return key.length == 32 ? key : nil;
}
+ (NSData *)audioForURI:(NSString *)uri {
    if(!uri.length || ![S6Settings hasAccount]) return nil;
    @synchronized(self) {
        NSDictionary *entry = [self index][uri]; if(!entry) return nil;
        NSData *key = [self localKey:NO]; NSData *blob = [NSData dataWithContentsOfFile:[self path:[[S6Utils sha1:uri] stringByAppendingString:@".audio"]]];
        if(!key || blob.length < 37 || blob.length > 64*1024*1024+36) return nil;
        NSData *iv=[blob subdataWithRange:NSMakeRange(0,16)], *cipher=[blob subdataWithRange:NSMakeRange(16,blob.length-36)];
        NSData *tag=[blob subdataWithRange:NSMakeRange(blob.length-20,20)];
        NSData *check=[S6Crypto hmacSHA1Key:[key subdataWithRange:NSMakeRange(16,16)] parts:@[iv,cipher]];
        if(![tag isEqual:check]) return nil;
        return [S6Crypto aes128CTR:cipher key:[key subdataWithRange:NSMakeRange(0,16)] iv:iv];
    }
}
+ (BOOL)saveItem:(S6PlaybackItem *)item error:(NSError **)error {
    if(!item.track.uri.length || !item.file.finished || item.file.error || !item.file.length || item.file.available != item.file.length) return NO;
    @synchronized(self) {
        NSDictionary *space=[[NSFileManager defaultManager] attributesOfFileSystemForPath:[self root] error:NULL];
        if([space[NSFileSystemFreeSize] unsignedLongLongValue] < item.file.length*2+32*1024*1024) { if(error)*error=S6MakeError(S6ErrorPlayback,L(@"Not enough free space.")); return NO; }
        NSData *key=[self localKey:YES], *iv=[S6Crypto randomBytes:16]; if(!key || !iv) return NO;
        NSData *plain=[NSData dataWithBytesNoCopy:(void *)item.file.bytes length:item.file.length freeWhenDone:NO];
        NSData *cipher=[S6Crypto aes128CTR:plain key:[key subdataWithRange:NSMakeRange(0,16)] iv:iv]; if(!cipher)return NO;
        NSMutableData *blob=[iv mutableCopy]; [blob appendData:cipher]; [blob appendData:[S6Crypto hmacSHA1Key:[key subdataWithRange:NSMakeRange(16,16)] parts:@[iv,cipher]]];
        NSString *path=[self path:[[S6Utils sha1:item.track.uri] stringByAppendingString:@".audio"]];
        if(![blob writeToFile:path options:NSDataWritingAtomic error:error])return NO;
        NSMutableDictionary *index=[self index]; index[item.track.uri]=@{@"track":[item.track toJSON], @"format":item.formatName ?: @"Ogg Vorbis", @"duration":@(item.durationMs), @"bytes":@(blob.length), @"date":@([[NSDate date] timeIntervalSince1970])};
        if(![index writeToFile:[self path:@"downloads.plist"] atomically:YES]) { [[NSFileManager defaultManager] removeItemAtPath:path error:NULL]; return NO; }
    }
    [self changed]; return YES;
}
+ (void)removeURI:(NSString *)uri { if(!uri.length)return; @synchronized(self) { NSMutableDictionary *i=[self index]; [i removeObjectForKey:uri]; [i writeToFile:[self path:@"downloads.plist"] atomically:YES]; [[NSFileManager defaultManager] removeItemAtPath:[self path:[[S6Utils sha1:uri] stringByAppendingString:@".audio"]] error:NULL]; } [self changed]; }
+ (void)deleteAccountData { @synchronized(self) { [[NSFileManager defaultManager] removeItemAtPath:[self root] error:NULL]; [S6Keychain setString:nil forKey:[@"offline.key." stringByAppendingString:[self accountID]]]; } [self changed]; }
+ (NSDictionary *)storageUsage {
    @synchronized(self) { unsigned long long audio=0,pages=0,artwork=0,other=0;
        for(NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:[self root] error:NULL]) { unsigned long long s=[[[NSFileManager defaultManager] attributesOfItemAtPath:[self path:n] error:NULL] fileSize]; if([n hasSuffix:@".audio"])audio+=s; else if([n hasPrefix:@"page-"] || [n hasPrefix:@"lyrics-"])pages+=s; else if([n hasPrefix:@"art-"])artwork+=s; else other+=s; }
        return @{@"audio":@(audio),@"pages":@(pages),@"other":@(other),@"artwork":@(artwork)};
    }
}
+ (void)saveCollection:(NSString *)uri title:(NSString *)title tracks:(NSArray *)tracks {
    if(!uri.length)return; @synchronized(self) { NSMutableDictionary *d=[[NSDictionary dictionaryWithContentsOfFile:[self path:@"collections.plist"]] mutableCopy] ?: [NSMutableDictionary dictionary]; NSMutableArray *ids=[NSMutableArray array]; for(S6Track *t in tracks)if(t.uri)[ids addObject:t.uri]; d[uri]=@{@"uri":uri,@"title":title ?: @"",@"tracks":ids}; [d writeToFile:[self path:@"collections.plist"] atomically:YES]; } [self changed];
}
+ (void)removeCollection:(NSString *)uri {
    if(!uri.length)return;@synchronized(self){NSMutableDictionary *d=[[NSDictionary dictionaryWithContentsOfFile:[self path:@"collections.plist"]] mutableCopy];[d removeObjectForKey:uri];[d writeToFile:[self path:@"collections.plist"] atomically:YES];}[self changed];
}
+ (NSArray *)collections { @synchronized(self) { return [[NSDictionary dictionaryWithContentsOfFile:[self path:@"collections.plist"]] allValues] ?: @[]; } }
+ (NSArray *)search:(NSString *)query {
    NSMutableArray *tracks=[NSMutableArray array];
    for(NSDictionary *entry in [self downloads]) { S6Track *t=[S6Track trackFromJSON:entry[@"track"]]; NSString *text=[NSString stringWithFormat:@"%@ %@ %@",t.name ?: @"",[t artistNames] ?: @"",t.album.name ?: @""]; if(!query.length || [text rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound)if(t)[tracks addObject:t]; }
    return tracks;
}
+ (NSDictionary *)selfTest {
    @synchronized(self) {
        NSString *test=[@"test-" stringByAppendingString:[[NSProcessInfo processInfo] globallyUniqueString]];
        [NSThread currentThread].threadDictionary[@"S6OfflineAccount"]=test;
        NSMutableDictionary *result=[NSMutableDictionary dictionary];NSString *dir=[self root];
        @try {
            S6Track *track=[S6Track trackFromJSON:@{@"id":@"0000000000000000000000",@"uri":@"spotify:track:0000000000000000000000",@"name":@"Offline fixture",@"is_playable":@YES,@"artists":@[@{@"id":@"0000000000000000000000",@"name":@"Test artist"}],@"album":@{@"id":@"0000000000000000000000",@"name":@"Test album"}}];
            NSData *plain=[@"Sixify offline storage fixture - integrity and account isolation" dataUsingEncoding:NSUTF8StringEncoding];
            S6PlaybackItem *item=[S6PlaybackItem new];item.track=track;item.file=[[S6AudioFile alloc] initWithData:plain];item.durationMs=1000;item.formatName=@"fixture";
            NSError *error=nil;BOOL saved=[self saveItem:item error:&error];NSData *roundtrip=[self audioForURI:track.uri];
            result[@"audioRoundtrip"]=@(saved && [plain isEqual:roundtrip]);
            NSString *audioPath=[dir stringByAppendingPathComponent:[[S6Utils sha1:track.uri] stringByAppendingString:@".audio"]];
            NSMutableData *blob=[[NSData dataWithContentsOfFile:audioPath] mutableCopy];
            result[@"encryptedAtRest"]=@(![[NSData dataWithContentsOfFile:audioPath] isEqual:plain]);
            if(blob.length>20){((uint8_t *)blob.mutableBytes)[18]^=1;[blob writeToFile:audioPath atomically:YES];}
            result[@"tamperingRejected"]=@([self audioForURI:track.uri]==nil);
            [self saveCollection:@"spotify:playlist:test" title:@"Fixture playlist" tracks:@[track]];
            result[@"collectionPersists"]=@([self collections].count==1);
            result[@"searchByArtist"]=@([self search:@"test artist"].count==1);
            result[@"searchByAlbum"]=@([self search:@"TEST ALBUM"].count==1);
            result[@"stableCacheKey"]=@([[self canonicalKey:@{@"a":@1,@"b":@[@2,@3]}] isEqual:[self canonicalKey:@{@"b":@[@2,@3],@"a":@1}]]);
            NSData *page=[@"{\"data\":{}}" dataUsingEncoding:NSUTF8StringEncoding];[self cacheData:page key:@"fixture-page"];
            result[@"pageRoundtrip"]=@([[self cachedData:@"fixture-page"] isEqual:page]);
            [NSThread currentThread].threadDictionary[@"S6OfflineAccount"]=[test stringByAppendingString:@"-other"];
            result[@"accountIsolated"]=@([self downloads].count==0 && ![self cachedData:@"fixture-page"]);
            [[NSFileManager defaultManager] removeItemAtPath:[self root] error:NULL];
            [NSThread currentThread].threadDictionary[@"S6OfflineAccount"]=test;
            [self removeURI:track.uri];result[@"removal"]=@([self downloads].count==0 && ![[NSFileManager defaultManager] fileExistsAtPath:audioPath]);
        } @finally {
            [[NSFileManager defaultManager] removeItemAtPath:dir error:NULL];[S6Keychain setString:nil forKey:[@"offline.key." stringByAppendingString:test]];
            [[NSThread currentThread].threadDictionary removeObjectForKey:@"S6OfflineAccount"];
        }
        return result;
    }
}
@end
