#import "S6PlaybackEngine.h"
#import "S6AudioFile.h"
#import "S6OfflineStore.h"
#import "S6VorbisDecoder.h"
#import "S6AudioOutput.h"
#import "S6Session.h"
#import "S6SpClient.h"
#import "S6Models.h"
#import "S6Proto.h"
#import "S6Crypto.h"
#import "S6Common.h"

static const NSUInteger S6ChunkFrames = 4096;

@interface S6PlaybackItem ()
@property (nonatomic) uint64_t outputStart;     // frames written to the output (since its last flush) before this item's first one
@property (nonatomic) uint64_t baseFrame;       // the decoder frame at outputStart
@property (nonatomic) BOOL askedForNext;
@end

@implementation S6PlaybackItem

// format numbers of metadata.proto, in order of preference for each quality
static NSArray *S6FormatsFor(S6Quality q)
{
    switch (q) {
        case S6QualityNormal: return @[ @0, @1, @2 ];
        case S6QualityHigh: return @[ @1, @2, @0 ];
        default: return @[ @2, @1, @0 ];
    }
}

static NSString *S6FormatName(uint64_t format)
{
    switch (format) {
        case 0: return @"Ogg Vorbis 96";
        case 1: return @"Ogg Vorbis 160";
        case 2: return @"Ogg Vorbis 320";
        default: return [NSString stringWithFormat:@"format %llu", format];
    }
}

// Only known Vorbis formats, ordered by the selected quality. Unknown formats
// must not silently become format 0. A key is requested for a track/file pair.
static void S6AppendFiles(NSMutableArray *result, NSMutableSet *seen, NSData *message, NSData *fallbackGid, S6Quality quality)
{
    NSData *gid = S6ProtoBytes(message, 1);
    if (gid.length != 16) gid = fallbackGid;
    if (gid.length != 16) return;
    for (NSNumber *wanted in S6FormatsFor(quality)) {
        for (NSData *file in S6ProtoAllBytes(message, 12)) {
            NSData *fileId = S6ProtoBytes(file, 1);
            uint64_t format = S6ProtoVarint(file, 2, UINT64_MAX);
            if (fileId.length != 20 || format != wanted.unsignedLongLongValue) continue;
            NSArray *pair = @[gid, fileId];
            if ([seen containsObject:pair]) continue;
            [seen addObject:pair];
            [result addObject:@[gid, fileId, wanted]];
        }
    }
}

static BOOL S6KeyRejected(NSError *error)
{
    return [error.domain isEqualToString:S6ErrorDomain] && error.code == S6ErrorAudioKeyRejected;
}

static NSArray *S6AuthorizeAudio(NSData *meta, NSData *gid, S6Quality quality, BOOL episode,
                                 NSData *(^loadAlternative)(NSData *),
                                 NSData *(^requestKey)(NSData *, NSData *, NSError **),
                                 NSError **error)
{
    NSMutableArray *candidates = [NSMutableArray array];
    NSMutableArray *inlineAlternatives = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    S6AppendFiles(candidates, seen, meta, gid, quality);
    NSArray *alternatives = episode ? @[] : S6ProtoAllBytes(meta, 13);
    for (NSData *alternative in alternatives) S6AppendFiles(inlineAlternatives, seen, alternative, gid, quality);

    // Discovery is not an authorization attempt. Inline metadata may list more
    // files than the request budget allows; a later full metadata response must
    // still be able to offer those untried files.
    NSMutableSet *attempted = [NSMutableSet set];
    __block NSError *failure = nil;
    __block NSUInteger requests = 0;
    NSArray *(^authorize)(NSArray *, NSUInteger) = ^NSArray *(NSArray *files, NSUInteger limit) {
        for (NSArray *candidate in files) {
            NSArray *pair = @[candidate[0], candidate[1]];
            if ([attempted containsObject:pair]) continue;
            if (requests >= limit || (failure && !S6KeyRejected(failure))) break;
            [attempted addObject:pair];
            requests++;
            NSError *attemptError = nil;
            NSData *key = requestKey(candidate[0], candidate[1], &attemptError);
            if (key) return @[candidate, key];
            failure = attemptError ?: S6MakeError(S6ErrorPlayback, L(@"This song cannot be played."));
        }
        return nil;
    };
    NSArray *authorized = authorize(candidates, 3);
    if (authorized) return authorized;
    authorized = authorize(inlineAlternatives, MAX((NSUInteger)3, requests + 1));
    if (authorized) return authorized;

    // Some linked tracks contain only an ID. Follow Spotify's links even if
    // the original listed audio files but every key was explicitly refused.
    // Keep metadata lookups and key requests bounded to this one track.
    NSMutableSet *lookedUp = [NSMutableSet setWithObject:gid];
    NSData *primaryID = S6ProtoBytes(meta, 1);
    if (primaryID.length == 16) [lookedUp addObject:primaryID];
    NSUInteger lookups = 0;
    BOOL hadKnownFiles = requests != 0;
    for (NSData *alternative in alternatives) {
        if (!loadAlternative || lookups == 2 || requests == 5 || (failure && !S6KeyRejected(failure))) break;
        NSData *alternativeID = S6ProtoBytes(alternative, 1);
        if (alternativeID.length != 16 || [lookedUp containsObject:alternativeID]) continue;
        [lookedUp addObject:alternativeID];
        lookups++;
        NSData *details = loadAlternative(alternativeID);
        NSData *returnedID = S6ProtoBytes(details, 1);
        NSMutableArray *linkedFiles = [NSMutableArray array];
        if (!returnedID || [returnedID isEqual:alternativeID])
            S6AppendFiles(linkedFiles, [NSMutableSet set], details, alternativeID, quality);
        NSUInteger limit = lookups == 2 ? 5 : hadKnownFiles ? requests + 1 : 3;
        authorized = authorize(linkedFiles, MIN(limit, (NSUInteger)5));
        if (authorized) return authorized;
    }
    if (error) *error = failure ?: S6MakeError(S6ErrorRestricted, episode ?
        L(@"This episode is not hosted on Spotify, it cannot be played here yet.") : L(@"This song is not available."));
    return nil;
}

+ (BOOL)audioCandidateSelfTest
{
    NSData *gid=[@"1234567890123456" dataUsingEncoding:NSUTF8StringEncoding];
    NSData *a=[@"aaaaaaaaaaaaaaaaaaaa" dataUsingEncoding:NSUTF8StringEncoding];
    NSData *b=[@"bbbbbbbbbbbbbbbbbbbb" dataUsingEncoding:NSUTF8StringEncoding];
    NSData *c=[@"cccccccccccccccccccc" dataUsingEncoding:NSUTF8StringEncoding];
    S6ProtoWriter *meta=[S6ProtoWriter writer];[meta bytes:gid field:1];
    for(NSArray *pair in @[@[a,@0],@[b,@1],@[a,@1],@[c,@99]]) {
        S6ProtoWriter *file=[S6ProtoWriter writer];[file bytes:pair[0] field:1];[file varint:[pair[1] unsignedLongLongValue] field:2];[meta message:file field:12];
    }
    S6ProtoWriter *missing=[S6ProtoWriter writer];[missing bytes:c field:1];[meta message:missing field:12];
    S6ProtoWriter *alternative=[S6ProtoWriter writer];
    S6ProtoWriter *file=[S6ProtoWriter writer];[file bytes:c field:1];[file varint:2 field:2];[alternative message:file field:12];[meta message:alternative field:13];
    NSMutableArray *asked = [NSMutableArray array];
    NSMutableArray *lookups = [NSMutableArray array];
    NSError *refusal = S6MakeError(S6ErrorAudioKeyRejected, @"fixture refusal");
    NSData *(^reject)(NSData *, NSData *, NSError **) = ^NSData *(NSData *trackID, NSData *fileID, NSError **error) {
        [asked addObject:@[trackID, fileID]];
        *error = refusal;
        return nil;
    };
    if (S6AuthorizeAudio(meta.data, gid, S6QualityHigh, NO, nil, reject, NULL) ||
        ![asked isEqual:@[@[gid,b], @[gid,a], @[gid,c]]]) return NO;
    [asked removeAllObjects];
    if (S6AuthorizeAudio(meta.data, gid, S6QualityHigh, YES, nil, reject, NULL) ||
        ![asked isEqual:@[@[gid,b], @[gid,a]]]) return NO;

    NSData *linkedID = [@"abcdefghijklmnop" dataUsingEncoding:NSUTF8StringEncoding];
    S6ProtoWriter *link = [S6ProtoWriter writer];
    [link bytes:linkedID field:1];
    S6ProtoWriter *unavailable = [S6ProtoWriter writer];
    [unavailable bytes:gid field:1];
    [unavailable message:file field:12];
    [unavailable message:link field:13];
    [unavailable message:link field:13];
    S6ProtoWriter *linked = [S6ProtoWriter writer];
    [linked bytes:linkedID field:1];
    [linked message:file field:12];
    NSData *(^load)(NSData *) = ^NSData *(NSData *identifier) {
        [lookups addObject:identifier];
        return [identifier isEqual:linkedID] ? linked.data : nil;
    };
    [asked removeAllObjects];
    NSArray *authorized = S6AuthorizeAudio(unavailable.data, gid, S6QualityHigh, NO, load,
        ^NSData *(NSData *trackID, NSData *fileID, NSError **error) {
            if ([trackID isEqual:linkedID]) {
                [asked addObject:@[trackID,fileID]];
                return gid;   // fixture key
            }
            return reject(trackID, fileID, error);
        }, NULL);
    if (![lookups isEqual:@[linkedID]] || ![asked isEqual:@[@[gid,c], @[linkedID,c]]] ||
        ![authorized isEqual:@[@[linkedID,c,@2],gid]]) return NO;
    [asked removeAllObjects];
    NSError *failure = nil;
    authorized = S6AuthorizeAudio(unavailable.data, gid, S6QualityHigh, NO,
        ^NSData *(NSData *identifier) { return meta.data; }, reject, &failure);
    if (authorized || failure != refusal || ![asked isEqual:@[@[gid,c]]]) return NO;
    [lookups removeAllObjects];
    NSError *transport = S6MakeError(S6ErrorTimeout, @"fixture timeout");
    authorized = S6AuthorizeAudio(unavailable.data, gid, S6QualityHigh, NO, load,
        ^NSData *(NSData *trackID, NSData *fileID, NSError **error) {
            *error = transport;
            return nil;
        }, &failure);
    if (authorized || lookups.count || failure != transport) return NO;

    // All primary qualities refuse. The inline alternative's first quality
    // refuses too, but its second quality is valid. Fetching full metadata
    // must not discard that file just because discovery has seen it before.
    NSData *d = [@"dddddddddddddddddddd" dataUsingEncoding:NSUTF8StringEncoding];
    NSData *e = [@"eeeeeeeeeeeeeeeeeeee" dataUsingEncoding:NSUTF8StringEncoding];
    S6ProtoWriter *primary = [S6ProtoWriter writer];
    [primary bytes:gid field:1];
    S6ProtoWriter *fullAlternative = [S6ProtoWriter writer];
    [fullAlternative bytes:linkedID field:1];
    for (NSArray *pair in @[@[a,@0], @[b,@1], @[c,@2]]) {
        S6ProtoWriter *audioFile = [S6ProtoWriter writer];
        [audioFile bytes:pair[0] field:1];[audioFile varint:[pair[1] unsignedLongLongValue] field:2];
        [primary message:audioFile field:12];
    }
    for (NSArray *pair in @[@[d,@1], @[e,@0]]) {
        S6ProtoWriter *audioFile = [S6ProtoWriter writer];
        [audioFile bytes:pair[0] field:1];[audioFile varint:[pair[1] unsignedLongLongValue] field:2];
        [fullAlternative message:audioFile field:12];
    }
    [primary message:fullAlternative field:13];
    [asked removeAllObjects];[lookups removeAllObjects];
    authorized = S6AuthorizeAudio(primary.data, gid, S6QualityHigh, NO,
        ^NSData *(NSData *identifier) { [lookups addObject:identifier];return fullAlternative.data; },
        ^NSData *(NSData *trackID, NSData *fileID, NSError **keyError) {
            if ([trackID isEqual:linkedID] && [fileID isEqual:e]) {
                [asked addObject:@[trackID,fileID]];return gid;
            }
            return reject(trackID,fileID,keyError);
        }, NULL);
    if (![asked isEqual:@[@[gid,b],@[gid,c],@[gid,a],@[linkedID,d],@[linkedID,e]]] ||
        ![lookups isEqual:@[linkedID]] || ![authorized isEqual:@[@[linkedID,e,@0],gid]]) return NO;

    // If every key refuses, do not retry an identical pair or exceed five.
    [asked removeAllObjects];[lookups removeAllObjects];failure = nil;
    authorized = S6AuthorizeAudio(primary.data, gid, S6QualityHigh, NO,
        ^NSData *(NSData *identifier) { [lookups addObject:identifier];return fullAlternative.data; }, reject, &failure);
    return !authorized && failure == refusal && asked.count == 5 &&
        [NSSet setWithArray:asked].count == asked.count && [lookups isEqual:@[linkedID]];
}

+ (S6PlaybackItem *)loadTrack:(S6Track *)track quality:(S6Quality)quality error:(NSError **)error
{
    NSDictionary *saved=[S6OfflineStore downloadForURI:track.uri];
    NSData *audio=saved ? [S6OfflineStore audioForURI:track.uri] : nil;
    if(saved && !audio)[S6OfflineStore removeURI:track.uri];
    if(audio) {
        S6PlaybackItem *item=[self new];item.track=track;item.durationMs=[saved[@"duration"] integerValue];item.formatName=saved[@"format"];
        item.file=[[S6AudioFile alloc] initWithData:audio];item.decoder=[[S6VorbisDecoder alloc] initWithFile:item.file];
        if([item.decoder open:error]) {
            item.decoder.totalFrames=(uint64_t)item.durationMs*(item.decoder.sampleRate ?: 44100)/1000;
            float gain=[S6Settings normalize]?powf(10.f,item.decoder.trackGainDb/20.f):1;
            if([S6Settings normalize] && gain*item.decoder.trackPeak>1)gain=1/item.decoder.trackPeak;
            item.gain=gain;return item;
        }
        // Corrupt local data is removed; the network can repair it on the next download.
        [S6OfflineStore removeURI:track.uri];
    }
    NSData *gid = S6GidFromBase62(track.trackId);
    if (!gid) { if (error) *error = S6MakeError(S6ErrorPlayback, L(@"This song cannot be played.")); return nil; }
    NSData *meta = track.isEpisode ? [S6SpClient episodeMetadata:gid error:error] : [S6SpClient trackMetadata:gid error:error];
    if (!meta) return nil;
    NSArray *authorized = S6AuthorizeAudio(meta, gid, quality, track.isEpisode, ^NSData *(NSData *alternativeID) {
        return [S6SpClient trackMetadata:alternativeID error:NULL];
    }, ^NSData *(NSData *trackID, NSData *fileID, NSError **keyError) {
        return [[S6Session shared] audioKeyForTrack:trackID file:fileID error:keyError];
    }, error);
    if (!authorized) return nil;
    NSArray *pick = authorized[0];
    NSData *key = authorized[1];
    NSData *fileId = pick[1];
    S6PlaybackItem *item = [[S6PlaybackItem alloc] init];item.track = track;
    item.durationMs = (NSInteger)S6ProtoZigzag(S6ProtoVarint(meta, 7, 0)) ?: track.durationMs;
    item.formatName = S6FormatName([pick[2] unsignedLongLongValue]);

    NSArray *urls = [S6SpClient cdnURLsForFile:fileId error:error];
    if (!urls) return nil;
    item.file = [[S6AudioFile alloc] initWithURLs:urls key:key];
    [item.file start];
    item.decoder = [[S6VorbisDecoder alloc] initWithFile:item.file];
    if (![item.decoder open:error]) {
        [item.file cancel];
        return nil;
    }
    int rate = item.decoder.sampleRate ?: 44100;
    item.decoder.totalFrames = (uint64_t)item.durationMs * (uint64_t)rate / 1000;
    float gain = 1;
    if ([S6Settings normalize]) {
        gain = powf(10.f, item.decoder.trackGainDb / 20.f);
        if (gain * item.decoder.trackPeak > 1.f) gain = 1.f / item.decoder.trackPeak;
    }
    item.gain = gain;
    S6Log(@"loaded %@: %@, %d Hz, gain %.1f dB (peak %.2f)", track.name, item.formatName, rate, item.decoder.trackGainDb, item.decoder.trackPeak);
    return item;
}

- (void)dealloc { [_file cancel]; }
- (void)cancel { [self.file cancel]; }

@end

@interface S6PlaybackEngine ()
@property (atomic, strong) S6PlaybackItem *currentItem;
@property (atomic, strong) S6PlaybackItem *nextItem;
@property (atomic) BOOL paused;
@property (atomic) BOOL buffering;
@end

@implementation S6PlaybackEngine {
    NSCondition *_cond;
    S6PlaybackItem *_decodingItem;      // what the thread decodes (the current item, or the next one once it started)
    NSInteger _pendingSeekMs;           // -1 = none
    uint64_t _generation;               // a new play request: the thread starts over
    uint64_t _framesWritten;            // into the output since its last flush
    BOOL _drained;                      // the last item is all decoded; finished once played
    S6AudioOutput *_output;
    S6PlaybackItem *_fadeNext;          // crossfading: the next song coming in under the end of this one
    uint64_t _fadeLength, _fadeDone;    // frames
}

+ (instancetype)shared
{
    static S6PlaybackEngine *engine;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ engine = [[S6PlaybackEngine alloc] init]; });
    return engine;
}

- (instancetype)init
{
    if ((self = [super init])) {
        _cond = [[NSCondition alloc] init];
        _pendingSeekMs = -1;
        _output = [S6AudioOutput shared];
        NSThread *t = [[NSThread alloc] initWithTarget:self selector:@selector(decodeLoop) object:nil];
        t.name = @"S6PlaybackEngine";
        t.threadPriority = 0.9;
        [t start];
        dispatch_async(dispatch_get_main_queue(), ^{
            [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(tick) userInfo:nil repeats:YES];
        });
    }
    return self;
}

#pragma mark - Commands (main thread)

- (void)playItem:(S6PlaybackItem *)item fromMs:(NSInteger)startMs paused:(BOOL)paused
{
    S6PlaybackItem *old;
    [_cond lock];
    old = self.currentItem;
    _generation++;
    _decodingItem = item;
    self.currentItem = item;
    S6PlaybackItem *oldNext = self.nextItem;
    self.nextItem = nil;
    S6PlaybackItem *oldFade = _fadeNext;
    _fadeNext = nil;
    _drained = NO;
    _framesWritten = 0;
    _pendingSeekMs = startMs > 0 ? startMs : -1;
    self.paused = paused;
    item.outputStart = 0;
    item.baseFrame = 0;
    [_output stop];            // (inside the lock: the thread cannot write old audio after this)
    [_output prepareForSampleRate:item.decoder.sampleRate ?: 44100];
    [_cond broadcast];
    [_cond unlock];
    if (old != item) [old cancel];
    if (oldNext != item) [oldNext cancel];
    if (oldFade && oldFade != item) [oldFade cancel];
    if (!paused) [_output play];
    [self.delegate engineDidStartItem:item];
}

- (void)queueNextItem:(S6PlaybackItem *)item
{
    [_cond lock];
    S6PlaybackItem *old = self.nextItem;
    self.nextItem = item;
    [_cond broadcast];
    [_cond unlock];
    if (old && old != item) [old cancel];
}

- (void)pause
{
    [_cond lock];
    self.paused = YES;
    [_cond unlock];
    [_output pause];
}

- (void)resume
{
    if (!self.currentItem) return;
    [_cond lock];
    self.paused = NO;
    [_cond broadcast];
    [_cond unlock];
    [_output play];
}

- (void)seekToMs:(NSInteger)ms
{
    S6PlaybackItem *dropped = nil;
    [_cond lock];
    if (!self.currentItem) { [_cond unlock]; return; }
    _pendingSeekMs = MAX(0, ms);
    if (_decodingItem && _decodingItem != self.currentItem) {
        // the next song had begun decoding behind this one: it is loaded again when its time comes
        dropped = _decodingItem;
        self.currentItem.askedForNext = NO;
    }
    if (_fadeNext) {
        // (a seek in the middle of a crossfade: the next song is loaded again when its time comes)
        dropped = _fadeNext;
        _fadeNext = nil;
        self.currentItem.askedForNext = NO;
    }
    _decodingItem = self.currentItem;
    _drained = NO;
    [_output flush];                      // wakes a writer waiting for room
    [_cond broadcast];
    [_cond unlock];
    [dropped cancel];
}

- (void)stop
{
    S6PlaybackItem *old, *oldNext;
    [_cond lock];
    _generation++;
    old = self.currentItem;
    oldNext = self.nextItem;
    S6PlaybackItem *oldFade = _fadeNext;
    _fadeNext = nil;
    _decodingItem = nil;
    self.currentItem = nil;
    self.nextItem = nil;
    _drained = NO;
    [_output stop];
    [_cond unlock];
    [old cancel];
    [oldNext cancel];
    [oldFade cancel];
}

- (NSInteger)positionMs
{
    S6PlaybackItem *item = self.currentItem;
    if (!item) return 0;
    double rate = item.decoder.sampleRate ?: 44100;
    uint64_t played = _output.framesPlayed;
    uint64_t intoItem = played > item.outputStart ? played - item.outputStart : 0;
    // (what is queued in the AudioQueue but not heard yet: about one buffer)
    uint64_t latency = (uint64_t)(0.09 * rate);
    intoItem = intoItem > latency ? intoItem - latency : 0;
    NSInteger ms = (NSInteger)((double)(item.baseFrame + intoItem) * 1000.0 / rate);
    return item.durationMs > 0 ? MIN(ms, item.durationMs) : ms;
}

#pragma mark - Main-thread bookkeeping

- (void)tick
{
    S6PlaybackItem *current = self.currentItem;
    if (!current) return;
    uint64_t played = _output.framesPlayed;
    S6PlaybackItem *decoding;
    BOOL drained;
    uint64_t written;
    [_cond lock];
    decoding = _decodingItem;
    drained = _drained;
    written = _framesWritten;
    [_cond unlock];
    // the gapless next item became audible
    if (decoding && decoding != current && played >= decoding.outputStart) {
        self.currentItem = decoding;
        [current cancel];
        [self.delegate engineDidStartItem:decoding];
        return;
    }
    if (drained && played >= written && !self.paused) {
        [_cond lock];
        _drained = NO;
        _decodingItem = nil;
        [_cond unlock];
        [_output stop];
        [self.delegate engineDidFinishItem:current];
        return;
    }
    BOOL buffering = !self.paused && _output.underrun && current.decoder.starved;
    if (buffering != self.buffering) self.buffering = buffering;
    if (!current.decoder.starved) _output.underrun = NO;
}

#pragma mark - The decoding thread

- (void)decodeLoop
{
    int16_t *buffer = malloc(S6ChunkFrames * 4);
    int16_t *mix = malloc(S6ChunkFrames * 4);
    while (YES) {
        @autoreleasepool {
            [_cond lock];
            while (!_decodingItem || ((self.paused || _drained) && _pendingSeekMs < 0)) [_cond wait];
            S6PlaybackItem *item = _decodingItem;
            NSInteger seekMs = _pendingSeekMs;
            _pendingSeekMs = -1;
            uint64_t generation = _generation;
            uint64_t outputGeneration = _output.generation;
            [_cond unlock];

            if (seekMs >= 0) {
                double rate = item.decoder.sampleRate ?: 44100;
                [_output stop];
                [item.decoder seekToFrame:(uint64_t)((double)seekMs * rate / 1000.0)];
                [_cond lock];
                BOOL current = generation == _generation;
                if (current) {
                    _framesWritten = 0;
                    item.outputStart = 0;
                    item.baseFrame = item.decoder.frame;
                }
                BOOL play = current && !self.paused;
                [_cond unlock];
                if (play) [_output play];
                continue;
            }

            if ([self crossfadeStep:item buffer:buffer mix:mix generation:generation outputGeneration:outputGeneration]) continue;

            NSInteger n = [item.decoder readFrames:buffer max:S6ChunkFrames gain:item.gain];
            if (n > 0) {
                NSUInteger written = [_output write:buffer count:(NSUInteger)n generation:outputGeneration];
                [_cond lock];
                if (generation == _generation && outputGeneration == _output.generation) _framesWritten += written;
                [_cond unlock];
            }
            if (!item.askedForNext && (item.file.finished || item.decoder.atEnd)) {
                item.askedForNext = YES;
                dispatch_async(dispatch_get_main_queue(), ^{ [self.delegate engineNeedsNextItem]; });
            }
            if (n < 0) {
                NSError *error = item.file.error ?: S6MakeError(S6ErrorPlayback, L(@"The song could not be decoded."));
                [_cond lock];
                BOOL current = generation == _generation && _decodingItem == item;
                if (current) _decodingItem = nil;
                [_cond unlock];
                if (current) dispatch_async(dispatch_get_main_queue(), ^{ [self.delegate engineDidFailItem:item error:error]; });
                continue;
            }
            if (item.decoder.atEnd) {
                [_cond lock];
                if (generation == _generation && _decodingItem == item) {
                    S6PlaybackItem *next = self.nextItem;
                    if (next && next.decoder.sampleRate == item.decoder.sampleRate) {
                        // gapless: the next song's frames follow right behind
                        self.nextItem = nil;
                        next.outputStart = _framesWritten;
                        next.baseFrame = next.decoder.frame;
                        _decodingItem = next;
                    } else {
                        _drained = YES;
                    }
                }
                [_cond unlock];
                continue;
            }
            if (n == 0 && item.decoder.starved) usleep(20000);
        }
    }
}

// Crossfading (Settings): once the song is within the fade's length of its end and the next one is ready, both are
// decoded and mixed (equal power) until this one ends; the next one then simply goes on. YES when this step was a fade.
- (BOOL)crossfadeStep:(S6PlaybackItem *)item buffer:(int16_t *)buffer mix:(int16_t *)mix generation:(uint64_t)generation outputGeneration:(uint64_t)outputGeneration
{
    NSInteger seconds = [S6Settings crossfadeSeconds];
    S6PlaybackItem *fade;
    [_cond lock];
    if (!_fadeNext && seconds > 0 && generation == _generation && _decodingItem == item) {
        S6PlaybackItem *next = self.nextItem;
        uint64_t rate = (uint64_t)(item.decoder.sampleRate ?: 44100);
        uint64_t total = item.decoder.totalFrames, length = (uint64_t)seconds * rate;
        if (next && next.decoder.sampleRate == item.decoder.sampleRate && total > length * 3 && item.decoder.frame + length >= total) {
            self.nextItem = nil;
            _fadeNext = next;
            _fadeLength = MAX((uint64_t)1, total - item.decoder.frame);
            _fadeDone = 0;
            next.outputStart = _framesWritten;
            next.baseFrame = next.decoder.frame;
        }
    }
    fade = _fadeNext;
    [_cond unlock];
    if (!fade) return NO;
    NSInteger n = [item.decoder readFrames:buffer max:S6ChunkFrames gain:item.gain];
    if (n > 0) {
        NSInteger m = [fade.decoder readFrames:mix max:(NSUInteger)n gain:fade.gain];
        if (m < 0) m = 0;
        if (m < n) memset(mix + m * 2, 0, (size_t)(n - m) * 4);
        for (NSInteger i = 0; i < n; i++) {
            float p = (float)(_fadeDone + (uint64_t)i) / (float)_fadeLength;
            if (p > 1.f) p = 1.f;
            float a = sqrtf(1.f - p), b = sqrtf(p);
            for (int c = 0; c < 2; c++) {
                float v = (float)buffer[i * 2 + c] * a + (float)mix[i * 2 + c] * b;
                buffer[i * 2 + c] = (int16_t)(v > 32767.f ? 32767.f : (v < -32768.f ? -32768.f : v));
            }
        }
        _fadeDone += (uint64_t)n;
        NSUInteger written = [_output write:buffer count:(NSUInteger)n generation:outputGeneration];
        [_cond lock];
        if (generation == _generation && outputGeneration == _output.generation) _framesWritten += written;
        [_cond unlock];
    }
    if (n < 0 || item.decoder.atEnd || _fadeDone >= _fadeLength) {
        // this song is over: the next one goes on by itself
        [_cond lock];
        if (generation == _generation && _decodingItem == item && _fadeNext == fade) {
            _decodingItem = fade;
            _fadeNext = nil;
        }
        [_cond unlock];
    } else if (n == 0 && item.decoder.starved) {
        usleep(20000);
    }
    return YES;
}

- (NSString *)debugState
{
    S6PlaybackItem *item = self.currentItem;
    return [NSString stringWithFormat:@"engine: %@ %@, %ld/%ld ms, %@, buffered %lu frames, file %lu/%lu%@%@",
            item ? item.track.name : @"idle", item.formatName ?: @"", (long)self.positionMs, (long)item.durationMs,
            self.paused ? @"paused" : (self.buffering ? @"buffering" : @"playing"), (unsigned long)_output.framesBuffered,
            (unsigned long)item.file.available, (unsigned long)item.file.length, self.nextItem ? @", next ready" : @"",
            item.file.error ? [NSString stringWithFormat:@", download error %@", item.file.error.localizedDescription] : @""];
}

@end
