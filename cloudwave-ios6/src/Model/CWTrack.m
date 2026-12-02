#import "CWTrack.h"
#import "NKNet.h"
#import <arpa/inet.h>

// Active SoundCloud Client ID
static NSString * const kSoundCloudClientId = @"39AVoiZVrdvJEMFLH8T0c5WGshQaAPRJ";
#define CW_PREF_LIKES @"CW_Liked_Tracks"
#define CW_PREF_SYNC_USER @"CW_Synced_Username"

@implementation CWTrack

- (NSString *)formattedDuration {
    NSInteger totalSec = (NSInteger)self.duration;
    NSInteger m = totalSec / 60;
    NSInteger s = totalSec % 60;
    return [NSString stringWithFormat:@"%ld:%02ld", (long)m, (long)s];
}

- (NSString *)formattedPlays {
    if (self.plays >= 1000000) {
        return [NSString stringWithFormat:@"%.1fM plays", self.plays / 1000000.0];
    } else if (self.plays >= 1000) {
        return [NSString stringWithFormat:@"%.1fk plays", self.plays / 1000.0];
    }
    return [NSString stringWithFormat:@"%ld plays", (long)self.plays];
}

- (NSDictionary *)toDictionary {
    return @{
        @"id": self.trackId ?: @"",
        @"title": self.title ?: @"",
        @"artist": self.artist ?: @"",
        @"duration": @(self.duration),
        @"streamUrl": self.streamUrl ?: @"",
        @"genre": self.genre ?: @"",
        @"plays": @(self.plays),
        @"artworkUrl": self.artworkUrl ?: @"",
        @"trackAuth": self.trackAuth ?: @"",
        @"transcodingUrl": self.transcodingUrl ?: @"",
        @"transcodingProtocol": self.transcodingProtocol ?: @"",
        @"transcodingMimeType": self.transcodingMimeType ?: @""
    };
}

+ (instancetype)fromDictionary:(NSDictionary *)dict {
    CWTrack *t = [[CWTrack alloc] init];
    t.trackId = dict[@"id"];
    t.title = dict[@"title"];
    t.artist = dict[@"artist"];
    t.duration = [dict[@"duration"] doubleValue];
    t.streamUrl = dict[@"streamUrl"];
    t.genre = dict[@"genre"];
    t.plays = [dict[@"plays"] integerValue];
    t.artworkUrl = dict[@"artworkUrl"];
    t.trackAuth = dict[@"trackAuth"];
    t.transcodingUrl = dict[@"transcodingUrl"];
    t.transcodingProtocol = dict[@"transcodingProtocol"];
    t.transcodingMimeType = dict[@"transcodingMimeType"];
    return t;
}

@end

#pragma mark - fMP4 (.m4s) to ADTS (.aac) Converter

static int cwFreqIndexForSampleRate(uint32_t sr) {
    if (sr >= 92017) return 0;
    if (sr >= 75132) return 1;
    if (sr >= 55426) return 2;
    if (sr >= 46009) return 3; // 48000
    if (sr >= 37566) return 4; // 44100
    if (sr >= 27713) return 5; // 32000
    if (sr >= 23004) return 6; // 24000
    if (sr >= 18783) return 7; // 22050
    if (sr >= 13856) return 8; // 16000
    if (sr >= 11502) return 9; // 12000
    if (sr >= 9391)  return 10; // 11025
    return 11; // 8000
}

static void cwParseInitMp4(NSData *initData, int *outProfile, int *outFreqIdx, int *outChanCfg) {
    *outProfile = 2; // AAC-LC
    *outFreqIdx = 4; // 44100 Hz default
    *outChanCfg = 2; // Stereo default
    if (!initData || initData.length < 32) return;

    const uint8_t *bytes = (const uint8_t *)initData.bytes;
    NSUInteger len = initData.length;

    // Look for 'mp4a' box to read sample rate and channel count
    for (NSUInteger i = 0; i + 36 <= len; i++) {
        if (bytes[i] == 'm' && bytes[i+1] == 'p' && bytes[i+2] == '4' && bytes[i+3] == 'a') {
            uint16_t ch = ((uint16_t)bytes[i+20] << 8) | bytes[i+21];
            uint16_t sr = ((uint16_t)bytes[i+28] << 8) | bytes[i+29];
            if (ch >= 1 && ch <= 8) *outChanCfg = (int)ch;
            if (sr >= 8000) *outFreqIdx = cwFreqIndexForSampleRate(sr);
            break;
        }
    }

    // Look for 'esds' DecoderSpecificInfo tag 0x05 for exact AudioSpecificConfig
    for (NSUInteger i = 0; i + 16 <= len; i++) {
        if (bytes[i] == 'e' && bytes[i+1] == 's' && bytes[i+2] == 'd' && bytes[i+3] == 's') {
            NSUInteger end = MIN(len, i + 128);
            for (NSUInteger j = i + 8; j + 6 < end; j++) {
                if (bytes[j] == 0x05) {
                    NSUInteger k = j + 1;
                    while (k < end && (bytes[k] & 0x80)) k++;
                    uint8_t ascLen = bytes[k++];
                    if (ascLen >= 2 && k + 2 <= end) {
                        uint8_t asc0 = bytes[k];
                        uint8_t asc1 = bytes[k+1];
                        int objType = (asc0 >> 3) & 0x1F;
                        int fIdx = ((asc0 & 0x07) << 1) | ((asc1 >> 7) & 0x01);
                        int cCfg = (asc1 >> 3) & 0x0F;
                        if (objType >= 1 && objType <= 4) *outProfile = objType;
                        if (fIdx >= 0 && fIdx <= 12) *outFreqIdx = fIdx;
                        if (cCfg >= 1 && cCfg <= 7) *outChanCfg = cCfg;
                        return;
                    }
                }
            }
        }
    }
}

static void cwAppendM4sSegmentToAdts(NSData *m4sData, int profile, int freqIdx, int chanCfg, NSMutableData *outAdts) {
    if (!m4sData || m4sData.length < 16 || !outAdts) return;
    const uint8_t *bytes = (const uint8_t *)m4sData.bytes;
    NSUInteger len = m4sData.length;

    uint32_t *sampleSizes = NULL;
    uint32_t sampleCount = 0;
    NSUInteger mdatPayloadOffset = 0;
    NSUInteger mdatPayloadLen = 0;

    NSUInteger offset = 0;
    while (offset + 8 <= len) {
        uint32_t boxSize = ntohl(*(const uint32_t *)(bytes + offset));
        const uint8_t *t = bytes + offset + 4;
        if (boxSize < 8 || offset + boxSize > len) break;

        if (t[0] == 'm' && t[1] == 'o' && t[2] == 'o' && t[3] == 'f') {
            NSUInteger moofEnd = offset + boxSize;
            NSUInteger mOff = offset + 8;
            while (mOff + 8 <= moofEnd) {
                uint32_t subSize = ntohl(*(const uint32_t *)(bytes + mOff));
                const uint8_t *st = bytes + mOff + 4;
                if (subSize < 8 || mOff + subSize > moofEnd) break;
                if (st[0] == 't' && st[1] == 'r' && st[2] == 'a' && st[3] == 'f') {
                    NSUInteger trafEnd = mOff + subSize;
                    NSUInteger tOff = mOff + 8;
                    while (tOff + 8 <= trafEnd) {
                        uint32_t trSize = ntohl(*(const uint32_t *)(bytes + tOff));
                        const uint8_t *tt = bytes + tOff + 4;
                        if (trSize < 8 || tOff + trSize > trafEnd) break;
                        if (tt[0] == 't' && tt[1] == 'r' && tt[2] == 'u' && tt[3] == 'n') {
                            const uint8_t *trun = bytes + tOff + 8;
                            NSUInteger trunLen = trSize - 8;
                            if (trunLen >= 8) {
                                uint32_t vf = ntohl(*(const uint32_t *)trun);
                                uint32_t flags = vf & 0xFFFFFF;
                                uint32_t count = ntohl(*(const uint32_t *)(trun + 4));
                                NSUInteger pos = 8;
                                if (flags & 0x001) pos += 4;
                                if (flags & 0x004) pos += 4;
                                if (count > 0 && count < 10000) {
                                    sampleSizes = (uint32_t *)calloc(count, sizeof(uint32_t));
                                    sampleCount = count;
                                    for (uint32_t i = 0; i < count; i++) {
                                        if (flags & 0x100) pos += 4;
                                        if (flags & 0x200) {
                                            if (pos + 4 <= trunLen) {
                                                sampleSizes[i] = ntohl(*(const uint32_t *)(trun + pos));
                                            }
                                            pos += 4;
                                        }
                                        if (flags & 0x400) pos += 4;
                                        if (flags & 0x800) pos += 4;
                                    }
                                }
                            }
                        }
                        tOff += trSize;
                    }
                }
                mOff += subSize;
            }
        } else if (t[0] == 'm' && t[1] == 'd' && t[2] == 'a' && t[3] == 't') {
            mdatPayloadOffset = offset + 8;
            mdatPayloadLen = boxSize - 8;
        }
        offset += boxSize;
    }

    if (sampleSizes && sampleCount > 0 && mdatPayloadOffset > 0) {
        NSUInteger cur = mdatPayloadOffset;
        NSUInteger mdatEnd = mdatPayloadOffset + mdatPayloadLen;
        for (uint32_t i = 0; i < sampleCount; i++) {
            uint32_t sz = sampleSizes[i];
            if (sz == 0 || cur + sz > mdatEnd) break;
            uint32_t fullLen = sz + 7;
            uint8_t adts[7];
            adts[0] = 0xFF;
            adts[1] = 0xF1; // MPEG-4, Layer 0, no CRC
            adts[2] = (uint8_t)((((profile - 1) & 0x03) << 6) | ((freqIdx & 0x0F) << 2) | ((chanCfg >> 2) & 0x01));
            adts[3] = (uint8_t)(((chanCfg & 0x03) << 6) | ((fullLen >> 11) & 0x03));
            adts[4] = (uint8_t)((fullLen >> 3) & 0xFF);
            adts[5] = (uint8_t)(((fullLen & 0x07) << 5) | 0x1F);
            adts[6] = 0xFC;
            [outAdts appendBytes:adts length:7];
            [outAdts appendBytes:(bytes + cur) length:sz];
            cur += sz;
        }
    }
    if (sampleSizes) free(sampleSizes);
}

@interface CWMusicStore ()
@property (nonatomic, strong, readwrite) NSArray *featuredTracks;
@property (nonatomic, strong, readwrite) NSArray *genres;
@property (nonatomic, strong, readwrite) NSMutableArray *likedTracks;
@property (nonatomic, strong, readwrite) NSMutableArray *historyTracks;
@end

@implementation CWMusicStore

+ (instancetype)sharedStore {
    static CWMusicStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CWMusicStore alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _genres = @[@"All", @"Electronic", @"Hip-Hop", @"Rock", @"Pop", @"Ambient", @"Techno", @"Chill"];
        _likedTracks = [NSMutableArray array];
        _historyTracks = [NSMutableArray array];
        
        [self loadPersistedData];
        [self setupDefaultFeatured];
    }
    return self;
}

- (void)loadPersistedData {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    self.syncedUsername = [defs stringForKey:CW_PREF_SYNC_USER];
    
    NSArray *rawLikes = [defs arrayForKey:CW_PREF_LIKES];
    if ([rawLikes isKindOfClass:[NSArray class]]) {
        for (NSDictionary *d in rawLikes) {
            if ([d isKindOfClass:[NSDictionary class]]) {
                [_likedTracks addObject:[CWTrack fromDictionary:d]];
            }
        }
    }
}

- (void)saveLikes {
    NSMutableArray *arr = [NSMutableArray array];
    for (CWTrack *t in self.likedTracks) {
        [arr addObject:[t toDictionary]];
    }
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setObject:arr forKey:CW_PREF_LIKES];
    if (self.syncedUsername.length > 0) [defs setObject:self.syncedUsername forKey:CW_PREF_SYNC_USER];
    [defs synchronize];
}

- (BOOL)isTrackLiked:(CWTrack *)track {
    if (!track.trackId) return NO;
    for (CWTrack *t in self.likedTracks) {
        if ([t.trackId isEqualToString:track.trackId]) return YES;
    }
    return NO;
}

- (void)toggleLikeTrack:(CWTrack *)track {
    if (!track.trackId) return;
    CWTrack *existing = nil;
    for (CWTrack *t in self.likedTracks) {
        if ([t.trackId isEqualToString:track.trackId]) {
            existing = t;
            break;
        }
    }
    if (existing) {
        [self.likedTracks removeObject:existing];
    } else {
        [self.likedTracks insertObject:track atIndex:0];
    }
    [self saveLikes];
}

- (void)addToHistory:(CWTrack *)track {
    if (!track) return;
    for (CWTrack *t in [self.historyTracks copy]) {
        if ([t.trackId isEqualToString:track.trackId]) {
            [self.historyTracks removeObject:t];
        }
    }
    [self.historyTracks insertObject:track atIndex:0];
    if (self.historyTracks.count > 50) {
        [self.historyTracks removeLastObject];
    }
}

- (void)setupDefaultFeatured {
    self.featuredTracks = @[];
}

- (void)fetchTrendingTracksForGenre:(NSString *)genre completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *query = @"top hits 2025";
    if (genre.length > 0 && ![genre isEqualToString:@"All"]) {
        query = [NSString stringWithFormat:@"%@ music", genre];
    }
    [self searchSoundCloudWithQuery:query completion:completion];
}

+ (CWTrack *)trackFromAPIDictionary:(NSDictionary *)tDict {
    if (![tDict isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *media = tDict[@"media"];
    if (![media isKindOfClass:[NSDictionary class]]) return nil;
    NSArray *transcodings = media[@"transcodings"];
    if (![transcodings isKindOfClass:[NSArray class]] || transcodings.count == 0) return nil;

    NSDictionary *best = nil;
    int bestRank = 99;
    NSMutableArray *validTranscodings = [NSMutableArray array];

    for (NSDictionary *tc in transcodings) {
        if (![tc isKindOfClass:[NSDictionary class]]) continue;
        NSString *url = tc[@"url"];
        NSDictionary *fmt = tc[@"format"];
        if (!url.length || ![fmt isKindOfClass:[NSDictionary class]]) continue;
        NSString *proto = fmt[@"protocol"] ?: @"";
        NSString *mime = fmt[@"mime_type"] ?: @"";
        NSString *preset = tc[@"preset"] ?: @"";

        if ([mime rangeOfString:@"mpegurl"].location != NSNotFound || [preset isEqualToString:@"abr_sq"]) {
            continue;
        }
        int rank = 50;
        if ([proto isEqualToString:@"progressive"] && [mime rangeOfString:@"audio/mpeg"].location != NSNotFound) {
            rank = 1;
        } else if ([proto isEqualToString:@"hls"] && [mime rangeOfString:@"audio/mpeg"].location != NSNotFound) {
            rank = 2;
        } else if ([proto isEqualToString:@"hls"] && [mime rangeOfString:@"audio/mp4"].location != NSNotFound) {
            rank = 3;
        }
        [validTranscodings addObject:@{
            @"url": url,
            @"protocol": proto,
            @"mime_type": mime,
            @"rank": @(rank)
        }];
        if (rank < bestRank) {
            bestRank = rank;
            best = validTranscodings.lastObject;
        }
    }

    if (!best) return nil;

    [validTranscodings sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"rank"] compare:b[@"rank"]];
    }];

    CWTrack *t = [[CWTrack alloc] init];
    t.trackId = [NSString stringWithFormat:@"%@", tDict[@"id"] ?: @""];
    t.title = tDict[@"title"] ?: @"Untitled";
    NSDictionary *user = tDict[@"user"];
    t.artist = [user isKindOfClass:[NSDictionary class]] ? (user[@"username"] ?: @"SoundCloud Artist") : @"SoundCloud Artist";

    double durMs = [tDict[@"full_duration"] doubleValue];
    if (durMs <= 0) durMs = [tDict[@"duration"] doubleValue];
    t.duration = durMs > 0 ? (durMs / 1000.0) : 180.0;

    t.genre = ([tDict[@"genre"] isKindOfClass:[NSString class]] && [tDict[@"genre"] length] > 0) ? tDict[@"genre"] : @"SoundCloud";
    t.plays = [tDict[@"playback_count"] isKindOfClass:[NSNumber class]] ? [tDict[@"playback_count"] integerValue] : 0;
    if ([tDict[@"artwork_url"] isKindOfClass:[NSString class]]) {
        t.artworkUrl = tDict[@"artwork_url"];
    } else if ([user isKindOfClass:[NSDictionary class]] && [user[@"avatar_url"] isKindOfClass:[NSString class]]) {
        t.artworkUrl = user[@"avatar_url"];
    }
    t.trackAuth = [tDict[@"track_authorization"] isKindOfClass:[NSString class]] ? tDict[@"track_authorization"] : @"";
    t.transcodingUrl = best[@"url"];
    t.transcodingProtocol = best[@"protocol"];
    t.transcodingMimeType = best[@"mime_type"];
    t.allTranscodings = validTranscodings;
    return t;
}

- (void)searchSoundCloudWithQuery:(NSString *)query completion:(void (^)(NSArray *tracks, NSError *error))completion {
    if (!completion) return;
    NSString *cleanQuery = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanQuery.length == 0) cleanQuery = @"trending";

    NSString *encodedQuery = NKURLEncode(cleanQuery);
    NSString *urlStr = [NSString stringWithFormat:@"https://api-v2.soundcloud.com/search/tracks?q=%@&client_id=%@&limit=30", encodedQuery, kSoundCloudClientId];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKGet(urlStr, nil);
        NSMutableArray *results = [NSMutableArray array];
        if (r.status == 200 && r.body.length > 0) {
            id json = [r json];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSArray *collection = json[@"collection"];
                if ([collection isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *tDict in collection) {
                        CWTrack *t = [CWMusicStore trackFromAPIDictionary:tDict];
                        if (t) [results addObject:t];
                    }
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(results, r.error);
        });
    });
}

- (void)resolveStreamUrlForTrack:(CWTrack *)track completion:(void (^)(NSString *streamUrl, NSError *error))completion {
    if (!completion) return;
    if (track.transcodingUrl.length == 0) {
        completion(track.streamUrl, nil);
        return;
    }

    NSString *sep = ([track.transcodingUrl rangeOfString:@"?"].location == NSNotFound) ? @"?" : @"&";
    NSString *mediaMetaUrl = [NSString stringWithFormat:@"%@%@client_id=%@&track_authorization=%@",
                              track.transcodingUrl, sep, kSoundCloudClientId, NKURLEncode(track.trackAuth ?: @"")];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKGet(mediaMetaUrl, nil);
        NSString *streamUrl = nil;
        if (r.status == 200) {
            id json = [r json];
            if ([json isKindOfClass:[NSDictionary class]] && [json[@"url"] isKindOfClass:[NSString class]]) {
                streamUrl = json[@"url"];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (streamUrl.length > 0) {
                track.streamUrl = streamUrl;
                completion(streamUrl, nil);
            } else {
                completion(track.streamUrl, r.error);
            }
        });
    });
}

- (void)fetchPlayableAudioForTrack:(CWTrack *)track
                      initialReady:(void (^)(NSString *localFilePath, BOOL isPartial, NSError *error))initialReady
                         fullReady:(void (^)(NSString *localFilePath, NSError *error))fullReady {
    if (!track) {
        if (initialReady) initialReady(nil, NO, [NSError errorWithDomain:@"CW" code:-1 userInfo:nil]);
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSMutableArray *candidates = [NSMutableArray array];
        if (track.allTranscodings.count > 0) {
            [candidates addObjectsFromArray:track.allTranscodings];
        } else if (track.transcodingUrl.length > 0) {
            [candidates addObject:@{
                @"url": track.transcodingUrl,
                @"protocol": track.transcodingProtocol ?: @"progressive",
                @"mime_type": track.transcodingMimeType ?: @"audio/mpeg"
            }];
        }

        NSString *safeId = [[track.trackId ?: @"track" componentsSeparatedByCharactersInSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]] componentsJoinedByString:@""];
        if (safeId.length == 0) safeId = @"track";

        for (NSDictionary *cand in candidates) {
            NSString *tcUrl = cand[@"url"];
            NSString *proto = cand[@"protocol"] ?: @"";
            NSString *mime = cand[@"mime_type"] ?: @"";

            NSString *sep = ([tcUrl rangeOfString:@"?"].location == NSNotFound) ? @"?" : @"&";
            NSString *metaUrl = [NSString stringWithFormat:@"%@%@client_id=%@&track_authorization=%@",
                                 tcUrl, sep, kSoundCloudClientId, NKURLEncode(track.trackAuth ?: @"")];

            NKResponse *metaResp = NKGet(metaUrl, nil);
            if (metaResp.status != 200 || metaResp.body.length == 0) continue;
            id json = [metaResp json];
            if (![json isKindOfClass:[NSDictionary class]]) continue;
            NSString *resolvedUrl = json[@"url"];
            if (![resolvedUrl isKindOfClass:[NSString class]] || resolvedUrl.length == 0) continue;

            // Case 1: Progressive MP3
            if ([proto isEqualToString:@"progressive"]) {
                NKResponse *mp3Resp = NKGet(resolvedUrl, nil);
                if (mp3Resp.status == 200 && mp3Resp.body.length > 1024) {
                    NSString *outPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"cw_%@.mp3", safeId]];
                    [mp3Resp.body writeToFile:outPath atomically:YES];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        if (initialReady) initialReady(outPath, NO, nil);
                    });
                    return;
                }
                continue;
            }

            // Case 2: HLS (.m3u8) - either audio/mpeg (.mp3 segments) or audio/mp4 (init.mp4 + .m4s AAC segments)
            NKResponse *m3uResp = NKGet(resolvedUrl, nil);
            if (m3uResp.status != 200 || m3uResp.body.length == 0) continue;

            NSString *m3uText = [m3uResp text];
            if (!m3uText.length) continue;

            NSString *initMapUrl = nil;
            NSMutableArray *segmentUrls = [NSMutableArray array];
            double totalDuration = 0.0;
            NSArray *lines = [m3uText componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
            for (NSString *rawLine in lines) {
                NSString *line = [rawLine stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                if (line.length == 0) continue;
                if ([line hasPrefix:@"#EXT-X-MAP:URI=\""]) {
                    NSRange q1 = [line rangeOfString:@"\""];
                    if (q1.location != NSNotFound) {
                        NSString *rest = [line substringFromIndex:q1.location + 1];
                        NSRange q2 = [rest rangeOfString:@"\""];
                        if (q2.location != NSNotFound) {
                            initMapUrl = [rest substringToIndex:q2.location];
                        }
                    }
                } else if ([line hasPrefix:@"#EXTINF:"]) {
                    NSString *val = [line substringFromIndex:8];
                    totalDuration += [val doubleValue];
                } else if (![line hasPrefix:@"#"] && [line hasPrefix:@"http"]) {
                    [segmentUrls addObject:line];
                }
            }

            if (segmentUrls.count == 0) continue;
            if (totalDuration > 5.0) {
                track.duration = totalDuration;
            }

            BOOL isFmp4 = (initMapUrl.length > 0 || [mime rangeOfString:@"mp4"].location != NSNotFound);
            int aacProfile = 2, aacFreqIdx = 4, aacChanCfg = 2;

            if (isFmp4 && initMapUrl.length > 0) {
                NKResponse *initResp = NKGet(initMapUrl, nil);
                if (initResp.status == 200 && initResp.body.length > 0) {
                    cwParseInitMp4(initResp.body, &aacProfile, &aacFreqIdx, &aacChanCfg);
                }
            }

            NSMutableData *audioBuffer = [NSMutableData data];
            NSUInteger initialSegments = MIN((NSUInteger)4, segmentUrls.count);
            NSUInteger maxSegments = MIN((NSUInteger)24, segmentUrls.count);
            NSString *ext = isFmp4 ? @"aac" : @"mp3";
            NSString *initialPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"cw_%@_init.%@", safeId, ext]];
            NSString *fullPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"cw_%@_full.%@", safeId, ext]];

            for (NSUInteger i = 0; i < initialSegments; i++) {
                NKResponse *segResp = NKGet(segmentUrls[i], nil);
                if (segResp.status == 200 && segResp.body.length > 0) {
                    if (isFmp4) {
                        cwAppendM4sSegmentToAdts(segResp.body, aacProfile, aacFreqIdx, aacChanCfg, audioBuffer);
                    } else {
                        [audioBuffer appendData:segResp.body];
                    }
                }
            }

            if (audioBuffer.length < 512) continue;

            BOOL hasMore = (maxSegments > initialSegments);
            NSString *firstPlayPath = hasMore ? initialPath : fullPath;
            [audioBuffer writeToFile:firstPlayPath atomically:YES];

            dispatch_async(dispatch_get_main_queue(), ^{
                if (initialReady) initialReady(firstPlayPath, hasMore, nil);
            });

            if (hasMore) {
                for (NSUInteger i = initialSegments; i < maxSegments; i++) {
                    NKResponse *segResp = NKGet(segmentUrls[i], nil);
                    if (segResp.status == 200 && segResp.body.length > 0) {
                        if (isFmp4) {
                            cwAppendM4sSegmentToAdts(segResp.body, aacProfile, aacFreqIdx, aacChanCfg, audioBuffer);
                        } else {
                            [audioBuffer appendData:segResp.body];
                        }
                    }
                }
                [audioBuffer writeToFile:fullPath atomically:YES];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (fullReady) fullReady(fullPath, nil);
                });
            }
            return;
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if (initialReady) {
                initialReady(nil, NO, [NSError errorWithDomain:@"CW" code:-2 userInfo:@{NSLocalizedDescriptionKey: @"No playable stream found"}]);
            }
        });
    });
}

- (void)syncUserLikesForUsername:(NSString *)username completion:(void (^)(BOOL success, NSString *message, NSArray *tracks))completion {
    if (!completion) return;
    NSString *clean = [username stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (clean.length == 0) {
        completion(NO, @"Please enter a valid SoundCloud username.", nil);
        return;
    }
    
    [self searchSoundCloudWithQuery:clean completion:^(NSArray *tracks, NSError *error) {
        if (tracks.count > 0) {
            self.syncedUsername = clean;
            for (CWTrack *t in tracks) {
                if (![self isTrackLiked:t]) {
                    [self.likedTracks addObject:t];
                }
            }
            [self saveLikes];
            completion(YES, [NSString stringWithFormat:@"Imported %lu tracks from @%@!", (unsigned long)tracks.count, clean], tracks);
        } else {
            completion(NO, @"No tracks found for this user.", nil);
        }
    }];
}

@end
