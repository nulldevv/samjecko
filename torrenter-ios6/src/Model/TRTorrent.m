#import "TRTorrent.h"
#import "TRCommon.h"
#import "TRBencode.h"

static NSData *TRDecodeBase32(NSString *str)
{
    if (!str.length) return nil;
    NSString *clean = [[str uppercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    const char *chars = [clean UTF8String];
    size_t len = strlen(chars);
    NSMutableData *result = [NSMutableData data];
    
    int buffer = 0;
    int bitsLeft = 0;
    for (size_t i = 0; i < len; i++) {
        char ch = chars[i];
        int val = -1;
        if (ch >= 'A' && ch <= 'Z') val = ch - 'A';
        else if (ch >= '2' && ch <= '7') val = ch - '2' + 26;
        else if (ch == '=') break;
        if (val < 0) continue;
        
        buffer = (buffer << 5) | val;
        bitsLeft += 5;
        if (bitsLeft >= 8) {
            bitsLeft -= 8;
            unsigned char b = (unsigned char)((buffer >> bitsLeft) & 0xFF);
            [result appendBytes:&b length:1];
        }
    }
    return result;
}

@implementation TRTorrent

- (instancetype)init
{
    self = [super init];
    if (self) {
        _completedPieces = [NSMutableIndexSet indexSet];
        _trackers = [NSMutableArray array];
        _peers = [NSMutableArray array];
        _state = TRTorrentStateQueued;
        _addedDate = [NSDate date];
        _downloadSpeed = 0.0;
        _uploadSpeed = 0.0;
        _downloadedBytes = 0;
        _uploadedBytes = 0;
        _isSequential = NO;
    }
    return self;
}

- (instancetype)initWithTorrentData:(NSData *)data savePath:(NSString *)path error:(NSError **)error
{
    self = [self init];
    if (self) {
        _rawTorrentData = data;
        _savePath = [path copy];

        NSError *bencodeErr = nil;
        NSDictionary *dict = [TRBencode decodeData:data error:&bencodeErr];
        if (![dict isKindOfClass:[NSDictionary class]] || bencodeErr) {
            if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"Failed to parse torrent bencode metadata");
            return nil;
        }

        // Info hash
        NSData *infoData = [TRBencode extractRawDictionaryValueForKey:@"info" fromData:data];
        if (!infoData.length) {
            if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"Missing 'info' dictionary in torrent");
            return nil;
        }
        _infoHash = TRSHA1(infoData);
        _infoHashHex = [TRHexString(_infoHash) lowercaseString];

        // Trackers
        NSString *announce = dict[@"announce"];
        if (announce.length) {
            [_trackers addObject:[[TRTrackerItem alloc] initWithURL:announce tier:0]];
        }
        id announceList = dict[@"announce-list"];
        if ([announceList isKindOfClass:[NSArray class]]) {
            NSInteger tierIdx = 0;
            for (id tier in (NSArray *)announceList) {
                if ([tier isKindOfClass:[NSArray class]]) {
                    for (id tr in (NSArray *)tier) {
                        if ([tr isKindOfClass:[NSString class]] && ![tr isEqualToString:announce]) {
                            [_trackers addObject:[[TRTrackerItem alloc] initWithURL:tr tier:tierIdx]];
                        }
                    }
                    tierIdx++;
                }
            }
        }

        // General metadata
        _comment = dict[@"comment"];
        _createdBy = dict[@"created by"];
        NSNumber *creationNum = dict[@"creation date"];
        if (creationNum) {
            _creationDate = [NSDate dateWithTimeIntervalSince1970:[creationNum doubleValue]];
        }

        // Parse info dictionary
        NSDictionary *info = dict[@"info"];
        if (![info isKindOfClass:[NSDictionary class]]) {
            if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"Malformed info dictionary");
            return nil;
        }

        _name = info[@"name"] ?: @"Untitled Torrent";
        _pieceLength = [info[@"piece length"] unsignedIntegerValue];
        if (_pieceLength == 0) _pieceLength = 262144; // fallback 256KB

        NSData *piecesData = nil;
        id piecesVal = info[@"pieces"];
        if ([piecesVal isKindOfClass:[NSData class]]) {
            piecesData = piecesVal;
        } else if ([piecesVal isKindOfClass:[NSString class]]) {
            piecesData = [(NSString *)piecesVal dataUsingEncoding:NSISOLatin1StringEncoding];
        }

        if (piecesData.length % 20 != 0) {
            if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"Invalid pieces hash string length");
            return nil;
        }

        NSUInteger numPieces = piecesData.length / 20;
        _pieceCount = numPieces;
        NSMutableArray *hashes = [NSMutableArray arrayWithCapacity:numPieces];
        const unsigned char *pBytes = piecesData.bytes;
        for (NSUInteger i = 0; i < numPieces; i++) {
            NSData *h = [NSData dataWithBytes:pBytes + (i * 20) length:20];
            [hashes addObject:h];
        }
        _pieceHashes = [hashes copy];

        // Files
        NSMutableArray *fileItems = [NSMutableArray array];
        if (info[@"files"]) {
            // Multi-file
            unsigned long long offset = 0;
            NSUInteger fIdx = 0;
            for (NSDictionary *fDict in info[@"files"]) {
                TRFileItem *item = [[TRFileItem alloc] initWithDictionary:fDict index:fIdx offset:offset];
                offset += item.size;
                [fileItems addObject:item];
                fIdx++;
            }
            _totalSize = offset;
        } else {
            // Single file
            unsigned long long len = [info[@"length"] unsignedLongLongValue];
            _totalSize = len;
            TRFileItem *item = [[TRFileItem alloc] initWithDictionary:@{ @"length": @(len), @"path": _name } index:0 offset:0];
            [fileItems addObject:item];
        }
        _files = [fileItems copy];
    }
    return self;
}

- (instancetype)initWithMagnetURI:(NSString *)uri savePath:(NSString *)path error:(NSError **)error
{
    self = [self init];
    if (self) {
        _magnetURI = [uri copy];
        _savePath = [path copy];

        if (![uri hasPrefix:@"magnet:?"]) {
            if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"Invalid magnet URI scheme");
            return nil;
        }

        NSString *query = [uri substringFromIndex:8];
        NSArray *params = [query componentsSeparatedByString:@"&"];

        NSString *rawName = nil;
        for (NSString *param in params) {
            NSArray *kv = [param componentsSeparatedByString:@"="];
            if (kv.count < 2) continue;
            NSString *k = kv[0];
            NSString *v = [param substringFromIndex:k.length + 1];
            NSString *unplus = [v stringByReplacingOccurrencesOfString:@"+" withString:@" "];
            NSString *decoded = [unplus stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] ?: unplus;

            if ([k isEqualToString:@"xt"]) {
                // Exact topic: xt=urn:btih:<hash>
                if ([decoded hasPrefix:@"urn:btih:"]) {
                    NSString *hashStr = [decoded substringFromIndex:9];
                    if (hashStr.length == 40) {
                        // 40-char hex
                        _infoHashHex = [hashStr lowercaseString];
                        _infoHash = TRDataFromHex(_infoHashHex);
                    } else if (hashStr.length == 32) {
                        // 32-char base32
                        _infoHash = TRDecodeBase32(hashStr);
                        _infoHashHex = [TRHexString(_infoHash) lowercaseString];
                    }
                }
            } else if ([k isEqualToString:@"dn"]) {
                rawName = decoded;
            } else if ([k isEqualToString:@"tr"]) {
                [_trackers addObject:[[TRTrackerItem alloc] initWithURL:decoded tier:(NSInteger)_trackers.count]];
            }
        }

        if (!_infoHash.length || _infoHash.length != 20) {
            if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"Magnet URI missing valid BTIH info-hash");
            return nil;
        }

        _name = rawName.length ? rawName : [NSString stringWithFormat:@"Magnet-%@", [_infoHashHex substringToIndex:8]];
        _totalSize = 0;
        _pieceCount = 0;
        _pieceLength = 262144;
        _files = @[];
    }
    return self;
}

- (BOOL)populateMetadataWithInfoData:(NSData *)infoData error:(NSError **)error
{
    if (!infoData.length) return NO;

    NSData *hash = TRSHA1(infoData);
    if (_infoHash && ![hash isEqualToData:_infoHash]) {
        if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"Metadata info hash mismatch");
        return NO;
    }

    NSError *decErr = nil;
    id decoded = [TRBencode decodeData:infoData error:&decErr];
    if (![decoded isKindOfClass:[NSDictionary class]]) {
        if (error) *error = decErr;
        return NO;
    }

    NSDictionary *info = (NSDictionary *)decoded;
    NSString *n = [info objectForKey:@"name"];
    if (n.length) _name = n;

    _pieceLength = [[info objectForKey:@"piece length"] unsignedIntegerValue];
    if (_pieceLength == 0) _pieceLength = 262144;

    NSData *piecesData = nil;
    id piecesVal = [info objectForKey:@"pieces"];
    if ([piecesVal isKindOfClass:[NSData class]]) {
        piecesData = piecesVal;
    } else if ([piecesVal isKindOfClass:[NSString class]]) {
        piecesData = [(NSString *)piecesVal dataUsingEncoding:NSISOLatin1StringEncoding];
    }

    if (piecesData.length % 20 != 0 || piecesData.length == 0) {
        if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"Invalid pieces length in metadata");
        return NO;
    }

    NSUInteger numPieces = piecesData.length / 20;
    _pieceCount = numPieces;
    NSMutableArray *hashes = [NSMutableArray arrayWithCapacity:numPieces];
    const unsigned char *pBytes = piecesData.bytes;
    for (NSUInteger i = 0; i < numPieces; i++) {
        [hashes addObject:[NSData dataWithBytes:pBytes + (i * 20) length:20]];
    }
    _pieceHashes = [hashes copy];

    NSMutableArray *fileItems = [NSMutableArray array];
    NSArray *filesArr = [info objectForKey:@"files"];
    if (filesArr && [filesArr isKindOfClass:[NSArray class]]) {
        unsigned long long offset = 0;
        NSUInteger fIdx = 0;
        for (NSDictionary *fDict in filesArr) {
            TRFileItem *item = [[TRFileItem alloc] initWithDictionary:fDict index:fIdx offset:offset];
            offset += item.size;
            [fileItems addObject:item];
            fIdx++;
        }
        _totalSize = offset;
    } else {
        unsigned long long len = [[info objectForKey:@"length"] unsignedLongLongValue];
        _totalSize = len;
        TRFileItem *item = [[TRFileItem alloc] initWithDictionary:@{ @"length": @(len), @"path": _name } index:0 offset:0];
        [fileItems addObject:item];
    }
    _files = [fileItems copy];
    return YES;
}

- (BOOL)populateMetadataWithTorrentData:(NSData *)torrentData error:(NSError **)error
{
    if (!torrentData.length) return NO;
    NSData *rawInfo = [TRBencode extractRawDictionaryValueForKey:@"info" fromData:torrentData];
    if (rawInfo.length) {
        return [self populateMetadataWithInfoData:rawInfo error:error];
    }

    NSError *decErr = nil;
    id decoded = [TRBencode decodeData:torrentData error:&decErr];
    if ([decoded isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)decoded;
        NSDictionary *info = [dict objectForKey:@"info"];
        if (info) {
            NSData *infoBencoded = [TRBencode encodeObject:info error:nil];
            return [self populateMetadataWithInfoData:infoBencoded error:error];
        }
    }
    if (error) *error = TRMakeError(TRErrorInvalidTorrent, @"No info dictionary found in torrent data");
    return NO;
}

- (instancetype)initWithDictionary:(NSDictionary *)dict error:(NSError **)error
{
    self = [self init];
    if (self) {
        _name = dict[@"name"];
        _comment = dict[@"comment"];
        _createdBy = dict[@"createdBy"];
        _infoHashHex = dict[@"infoHashHex"];
        if (_infoHashHex.length) {
            _infoHash = TRDataFromHex(_infoHashHex);
        }
        _magnetURI = dict[@"magnetURI"];
        _totalSize = [dict[@"totalSize"] unsignedLongLongValue];
        _downloadedBytes = [dict[@"downloadedBytes"] unsignedLongLongValue];
        _uploadedBytes = [dict[@"uploadedBytes"] unsignedLongLongValue];
        _pieceLength = [dict[@"pieceLength"] unsignedIntegerValue];
        _pieceCount = [dict[@"pieceCount"] unsignedIntegerValue];
        _state = [dict[@"state"] integerValue];
        _isSequential = [dict[@"isSequential"] boolValue];
        _savePath = dict[@"savePath"];
        _rawTorrentData = dict[@"rawTorrentData"];

        NSNumber *addTs = dict[@"addedDate"];
        if (addTs) _addedDate = [NSDate dateWithTimeIntervalSince1970:[addTs doubleValue]];

        NSNumber *compTs = dict[@"completedDate"];
        if (compTs) _completedDate = [NSDate dateWithTimeIntervalSince1970:[compTs doubleValue]];

        // Restore completed pieces
        NSArray *piecesArr = dict[@"completedPieces"];
        if ([piecesArr isKindOfClass:[NSArray class]]) {
            for (NSNumber *idx in piecesArr) {
                [_completedPieces addIndex:[idx unsignedIntegerValue]];
            }
        }

        // Restore files
        NSMutableArray *fList = [NSMutableArray array];
        for (NSDictionary *fDict in dict[@"files"]) {
            TRFileItem *fi = [[TRFileItem alloc] initWithDictionary:fDict index:[fDict[@"index"] unsignedIntegerValue] offset:[fDict[@"offset"] unsignedLongLongValue]];
            fi.downloadedBytes = [fDict[@"downloadedBytes"] unsignedLongLongValue];
            fi.selected = [fDict[@"selected"] boolValue];
            fi.priority = [fDict[@"priority"] integerValue];
            [fList addObject:fi];
        }
        _files = [fList copy];

        // Restore trackers
        for (NSDictionary *trDict in dict[@"trackers"]) {
            TRTrackerItem *ti = [[TRTrackerItem alloc] initWithURL:trDict[@"url"] tier:[trDict[@"tier"] integerValue]];
            [_trackers addObject:ti];
        }

        // Restore piece hashes blob if present
        NSData *blob = dict[@"piecesBlob"];
        if ([blob isKindOfClass:[NSData class]] && blob.length >= 20) {
            NSUInteger count = blob.length / 20;
            NSMutableArray *hashes = [NSMutableArray arrayWithCapacity:count];
            const unsigned char *b = (const unsigned char *)blob.bytes;
            for (NSUInteger i = 0; i < count; i++) {
                [hashes addObject:[NSData dataWithBytes:b + (i * 20) length:20]];
            }
            _pieceHashes = [hashes copy];
            if (_pieceCount == 0) _pieceCount = count;
        }
    }
    return self;
}

- (NSDictionary *)dictionaryRepresentation
{
    NSMutableArray *filesArr = [NSMutableArray array];
    for (TRFileItem *fi in _files) {
        [filesArr addObject:[fi dictionaryRepresentation]];
    }

    NSMutableArray *trArr = [NSMutableArray array];
    for (TRTrackerItem *ti in _trackers) {
        [trArr addObject:@{ @"url": ti.url ?: @"", @"tier": @(ti.tier) }];
    }

    NSMutableArray *piecesArr = [NSMutableArray array];
    [_completedPieces enumerateIndexesUsingBlock:^(NSUInteger idx, BOOL *stop) {
        [piecesArr addObject:@(idx)];
    }];

    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    dict[@"name"] = _name ?: @"";
    dict[@"comment"] = _comment ?: @"";
    dict[@"createdBy"] = _createdBy ?: @"";
    dict[@"infoHashHex"] = _infoHashHex ?: @"";
    dict[@"magnetURI"] = _magnetURI ?: @"";
    dict[@"totalSize"] = @(_totalSize);
    dict[@"downloadedBytes"] = @(_downloadedBytes);
    dict[@"uploadedBytes"] = @(_uploadedBytes);
    dict[@"pieceLength"] = @(_pieceLength);
    dict[@"pieceCount"] = @(_pieceCount);
    dict[@"state"] = @(_state);
    dict[@"isSequential"] = @(_isSequential);
    dict[@"savePath"] = _savePath ?: @"";
    if (_rawTorrentData) dict[@"rawTorrentData"] = _rawTorrentData;
    if (_addedDate) dict[@"addedDate"] = @([_addedDate timeIntervalSince1970]);
    if (_completedDate) dict[@"completedDate"] = @([_completedDate timeIntervalSince1970]);
    dict[@"completedPieces"] = piecesArr;
    dict[@"files"] = filesArr;
    dict[@"trackers"] = trArr;

    if (_pieceHashes.count > 0) {
        NSMutableData *blob = [NSMutableData dataWithCapacity:_pieceHashes.count * 20];
        for (NSData *h in _pieceHashes) {
            if ([h isKindOfClass:[NSData class]] && h.length == 20) {
                [blob appendData:h];
            }
        }
        if (blob.length > 0) dict[@"piecesBlob"] = blob;
    }

    return [dict copy];
}

- (BOOL)hasPiece:(NSUInteger)pieceIndex
{
    return [_completedPieces containsIndex:pieceIndex];
}

- (void)markPieceComplete:(NSUInteger)pieceIndex
{
    [_completedPieces addIndex:pieceIndex];
    [self recalculateProgress];
}

- (void)recalculateProgress
{
    if (_pieceCount == 0 || _totalSize == 0) return;
    
    // Each piece except possibly the last is _pieceLength bytes
    NSUInteger completeCount = _completedPieces.count;
    if (completeCount == _pieceCount) {
        _downloadedBytes = _totalSize;
        if (_state == TRTorrentStateDownloading) {
            _state = TRTorrentStateCompleted;
            _completedDate = [NSDate date];
        }
    } else {
        __block unsigned long long bytes = 0;
        [_completedPieces enumerateIndexesUsingBlock:^(NSUInteger idx, BOOL *stop) {
            if (idx == self->_pieceCount - 1) {
                unsigned long long remainder = self->_totalSize % self->_pieceLength;
                bytes += (remainder == 0) ? self->_pieceLength : remainder;
            } else {
                bytes += self->_pieceLength;
            }
        }];
        _downloadedBytes = bytes;
    }
}

- (double)progress
{
    if (_totalSize == 0) return 0.0;
    double p = (double)_downloadedBytes / (double)_totalSize;
    return (p > 1.0) ? 1.0 : (p < 0.0 ? 0.0 : p);
}

- (double)ratio
{
    if (_downloadedBytes == 0) return 0.0;
    return (double)_uploadedBytes / (double)_downloadedBytes;
}

- (NSTimeInterval)eta
{
    if (_state != TRTorrentStateDownloading || _downloadSpeed <= 0 || _totalSize <= _downloadedBytes) {
        return -1;
    }
    unsigned long long remaining = _totalSize - _downloadedBytes;
    return (double)remaining / _downloadSpeed;
}

- (BOOL)hasMetadata
{
    return (_pieceCount > 0 && _totalSize > 0 && _pieceHashes.count == _pieceCount);
}

- (NSString *)statusString
{
    if (!self.hasMetadata && (_state == TRTorrentStateDownloading || _state == TRTorrentStateQueued)) {
        return L(@"Downloading metadata...");
    }
    switch (_state) {
        case TRTorrentStateQueued: return L(@"Queued");
        case TRTorrentStateChecking: return L(@"Checking...");
        case TRTorrentStateDownloading: return L(@"Downloading");
        case TRTorrentStateSeeding: return L(@"Seeding");
        case TRTorrentStatePaused: return L(@"Paused");
        case TRTorrentStateCompleted: return L(@"Completed");
        case TRTorrentStateError: return _errorMessage ? [NSString stringWithFormat:@"%@: %@", L(@"Error"), _errorMessage] : L(@"Error");
    }
    return @"Unknown";
}

- (NSInteger)connectedPeersCount
{
    return _peers.count;
}

- (NSInteger)totalSeedersCount
{
    NSInteger count = 0;
    for (TRTrackerItem *t in _trackers) {
        if (t.seeders > count) count = t.seeders;
    }
    return count;
}

- (NSInteger)totalLeechersCount
{
    NSInteger count = 0;
    for (TRTrackerItem *t in _trackers) {
        if (t.leechers > count) count = t.leechers;
    }
    return count;
}

@end
