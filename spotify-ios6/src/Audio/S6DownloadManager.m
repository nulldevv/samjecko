#import "S6DownloadManager.h"
#import "S6OfflineStore.h"
#import "S6PlaybackEngine.h"
#import "S6AudioFile.h"
#import "S6Models.h"
#import "S6Catalog.h"
#import "S6Router.h"
#import "S6Settings.h"
#import "S6Session.h"
#import "S6SpClient.h"
#import "S6ImageLoader.h"
#import "S6Utils.h"
#import "S6Common.h"
@interface S6DownloadManager ()
@property(atomic) NSUInteger generation;
@end
@implementation S6DownloadManager {
    NSMutableArray *_jobs;
    NSString *_account;
    S6PlaybackItem *_active;
    BOOL _busy;
    NSTimer *_timer;
}
+ (instancetype)shared { static S6DownloadManager *m; static dispatch_once_t once; dispatch_once(&once,^{m=[self new];});return m; }
- (instancetype)init {
    if((self=[super init])) { [self accountChanged]; [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(accountChanged) name:S6SettingsDidChangeNotification object:nil]; _timer=[NSTimer scheduledTimerWithTimeInterval:3 target:self selector:@selector(pump) userInfo:nil repeats:YES]; }
    return self;
}
- (void)accountChanged {
    NSString *a=[S6OfflineStore accountID]; if([a isEqual:_account])return;
    self.generation++; [_active cancel]; _active=nil; _busy=NO; _account=a;
    _jobs=[[NSArray arrayWithContentsOfFile:[[S6OfflineStore root] stringByAppendingPathComponent:@"queue.plist"]] mutableCopy] ?: [NSMutableArray array];
    _paused=[[NSUserDefaults standardUserDefaults] boolForKey:[@"downloads.paused." stringByAppendingString:a]];
    for(NSMutableDictionary *j in [_jobs copy]) { NSUInteger i=[_jobs indexOfObjectIdenticalTo:j]; NSMutableDictionary *m=[j mutableCopy]; if([m[@"state"] isEqual:@"downloading"])m[@"state"]=@"queued";_jobs[i]=m; }
}
- (NSArray *)jobs { return [_jobs copy]; }
- (void)save { [_jobs writeToFile:[[S6OfflineStore root] stringByAppendingPathComponent:@"queue.plist"] atomically:YES]; [[NSNotificationCenter defaultCenter] postNotificationName:S6DownloadsDidChangeNotification object:nil]; }
- (void)setPaused:(BOOL)paused { _paused=paused; [[NSUserDefaults standardUserDefaults] setBool:paused forKey:[@"downloads.paused." stringByAppendingString:_account]]; if(paused) { self.generation++; [_active cancel]; _active=nil; _busy=NO; for(NSMutableDictionary *j in _jobs)if([j[@"state"] isEqual:@"downloading"])j[@"state"]=@"queued"; } [self save]; if(!paused)[self pump]; }
- (void)enqueueTracks:(NSArray *)tracks context:(NSString *)uri title:(NSString *)title {
    [S6OfflineStore saveCollection:uri title:title tracks:tracks];
    for(S6Track *t in tracks) {
        if(!t.uri.length || !t.playable || [S6OfflineStore downloadForURI:t.uri])continue;
        BOOL exists=NO;for(NSDictionary *j in _jobs)if([j[@"uri"] isEqual:t.uri]){exists=YES;break;} if(exists)continue;
        [_jobs addObject:[@{@"uri":t.uri,@"track":[t toJSON],@"state":@"queued",@"quality":@([S6Settings downloadQuality]),@"progress":@0} mutableCopy]];
    } [self save];[self pump];
}
- (void)refreshPlaylist:(NSDictionary *)collection offset:(NSInteger)offset into:(NSMutableArray *)all account:(NSString *)account {
    [S6Catalog playlist:collection[@"uri"] offset:offset limit:100 completion:^(S6Playlist *playlist,NSArray *tracks,NSInteger total,NSError *error){
        if(![account isEqual:[S6OfflineStore accountID]])return;
        if(error){[S6Router toast:error.localizedDescription];return;}
        [all addObjectsFromArray:tracks ?: @[]];
        if(tracks.count && all.count<(NSUInteger)MIN(total,3000)){[self refreshPlaylist:collection offset:offset+tracks.count into:all account:account];return;}
        [self enqueueTracks:all context:collection[@"uri"] title:playlist.name ?: collection[@"title"]];
    }];
}
- (void)refreshCollection:(NSDictionary *)collection {
    NSString *uri=collection[@"uri"],*account=[S6OfflineStore accountID];
    if([uri hasPrefix:@"spotify:playlist:"]){[self refreshPlaylist:collection offset:0 into:[NSMutableArray array] account:account];}
    else if([uri hasPrefix:@"spotify:album:"])[S6Catalog album:uri completion:^(S6Album *album,NSError *error){if(![account isEqual:[S6OfflineStore accountID]])return;if(error)[S6Router toast:error.localizedDescription];else[self enqueueTracks:album.tracks context:uri title:album.name];}];
}
- (void)retryFailed { for(NSMutableDictionary *j in _jobs)if([j[@"state"] isEqual:@"failed"]){j[@"state"]=@"queued";[j removeObjectForKey:@"error"];[j removeObjectForKey:@"attempts"];[j removeObjectForKey:@"retryAt"];} [self save];[self pump]; }
- (void)removeURI:(NSString *)uri {
    BOOL active=NO;for(NSDictionary *j in _jobs)if([j[@"uri"] isEqual:uri]&&[j[@"state"] isEqual:@"downloading"])active=YES;
    if(active){self.generation++;[_active cancel];_active=nil;_busy=NO;}
    NSIndexSet *ids=[_jobs indexesOfObjectsPassingTest:^BOOL(NSDictionary *j,NSUInteger i,BOOL *stop){return [j[@"uri"] isEqual:uri];}];[_jobs removeObjectsAtIndexes:ids];[S6OfflineStore removeURI:uri];[self save];[self pump];
}
- (void)cancelAll { self.generation++;[_active cancel];_active=nil;_busy=NO;[_jobs removeAllObjects];[self save]; }
- (void)pump {
    if(_busy || _paused || [S6Settings offlineMode] || [S6Session shared].state!=S6SessionStateReady || ![S6Settings hasAccount])return;
    NSMutableDictionary *job=nil;for(NSMutableDictionary *j in _jobs)if([j[@"state"] isEqual:@"queued"] && [j[@"retryAt"] doubleValue]<=[[NSDate date] timeIntervalSince1970]){job=j;break;}if(!job)return;
    _busy=YES;job[@"state"]=@"downloading";[self save];NSUInteger gen=++self.generation;NSString *account=[_account copy];
    S6Track *track=[S6Track trackFromJSON:job[@"track"]];S6Quality quality=(S6Quality)[job[@"quality"] integerValue];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_BACKGROUND,0),^{ @autoreleasepool {
        NSError *error=nil; S6PlaybackItem *item=[S6PlaybackItem loadTrack:track quality:quality error:&error];
        dispatch_async(dispatch_get_main_queue(),^{ if(gen==self.generation)self->_active=item;else[item cancel]; });
        NSTimeInterval lastProgress=0;
        while(item && !item.file.finished) {
            if(gen!=self.generation){[item cancel];break;}
            [item.file waitForBytes:MIN(item.file.length,item.file.available+65536) timeout:1];
            NSTimeInterval now=[NSDate timeIntervalSinceReferenceDate];if(now-lastProgress<0.25)continue;lastProgress=now;
            float progress=item.file.length?(float)item.file.available/item.file.length:0;
            dispatch_async(dispatch_get_main_queue(),^{if(gen==self.generation){job[@"progress"]=@(progress);[[NSNotificationCenter defaultCenter] postNotificationName:S6DownloadsDidChangeNotification object:nil];}});
        }
        if(!error)error=item.file.error;
        BOOL persisted=NO;
        if(gen==self.generation && item && !error)persisted=[S6OfflineStore saveItem:item account:account error:&error];
        dispatch_async(dispatch_get_main_queue(),^{
            if(gen!=self.generation || ![account isEqual:[S6OfflineStore accountID]]){[item cancel];return;}
            NSError *saveError=error;BOOL ok=persisted;
            self->_active=nil;self->_busy=NO;
            if(ok){[self->_jobs removeObjectIdenticalTo:job]; [[S6ImageLoader shared] loadImage:[track imageURLForSize:600] maxPixels:600 completion:^(UIImage *im){if(im && [account isEqual:[S6OfflineStore accountID]])[S6OfflineStore pinArtwork:UIImageJPEGRepresentation(im,0.85) url:[track imageURLForSize:600]];}];[S6SpClient lyricsForTrack:track.trackId completion:^(NSDictionary *json,NSError *e){}];}
            else {
                NSUInteger attempts=[job[@"attempts"] unsignedIntegerValue]+1;job[@"attempts"]=@(attempts);
                BOOL transient=saveError.code==429 || saveError.code>=500 || saveError.code==S6ErrorNetwork || saveError.code==S6ErrorTimeout || saveError.code==S6ErrorConnect || saveError.code==S6ErrorConnectionLost;
                job[@"state"]=(transient && attempts<=3)?@"queued":@"failed";
                if(transient)job[@"retryAt"]=@([[NSDate date] timeIntervalSince1970]+(saveError.code==429?300:15*attempts));
                job[@"error"]=saveError.localizedDescription ?: L(@"Download failed");
                if(saveError.code==S6ErrorAudioKeyRejected)self.paused=YES;
            }
            [item cancel];[self save];[self pump];
        });
    }});
}
@end
