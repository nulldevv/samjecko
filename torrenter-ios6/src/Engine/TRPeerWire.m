#import "TRPeerWire.h"
#import "TRCommon.h"
#import "TRBencode.h"
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <fcntl.h>
#import <unistd.h>
#import <poll.h>

static NSString *TRIdentifyClientFromPeerId(const char *pid)
{
    if (!pid || strlen(pid) < 8) return @"BitTorrent Peer";
    if (pid[0] == '-' && pid[7] == '-') {
        char tag[3] = { pid[1], pid[2], '\0' };
        if (strcmp(tag, "LT") == 0) return @"LibreTorrent";
        if (strcmp(tag, "qB") == 0) return @"qBittorrent";
        if (strcmp(tag, "UT") == 0) return @"uTorrent";
        if (strcmp(tag, "TR") == 0) return @"Torrenter";
        if (strcmp(tag, "DE") == 0) return @"Deluge";
        if (strcmp(tag, "AZ") == 0) return @"Vuze";
        if (strcmp(tag, "BT") == 0) return @"BitTorrent";
        if (strcmp(tag, "KT") == 0) return @"KTorrent";
    }
    return @"BitTorrent Client";
}

@interface TRPeerWire () {
    int _sock;
    BOOL _running;
    BOOL _handshakeDone;
    BOOL _peerSupportsExtensions;
    NSInteger _peerUtMetadataId;
    NSUInteger _peerMetadataSize;
    NSThread *_workerThread;
    NSString *_myPeerId;
    NSMutableData *_readBuffer;
    NSMutableData *_bitfield;
    BOOL _peerHasAll;
}
@end

@implementation TRPeerWire

- (BOOL)peerHasAll
{
    return _peerHasAll;
}

- (NSData *)bitfield
{
    return _bitfield;
}

- (BOOL)peerHasPiece:(NSUInteger)pieceIndex
{
    if (_peerHasAll) return YES;
    if (!_bitfield) return NO;
    NSUInteger byteIdx = pieceIndex / 8;
    if (byteIdx >= _bitfield.length) return NO;
    const uint8_t *bf = (const uint8_t *)_bitfield.bytes;
    return (bf[byteIdx] & (1 << (7 - (pieceIndex % 8)))) != 0;
}


- (instancetype)initWithPeerItem:(TRPeerItem *)peerItem torrent:(TRTorrent *)torrent myPeerId:(NSString *)myPeerId
{
    self = [super init];
    if (self) {
        _peerItem = peerItem;
        _torrent = torrent;
        _myPeerId = [myPeerId copy];
        _sock = -1;
        _isChoked = YES;
        _peerChoking = YES;
        _readBuffer = [NSMutableData data];
    }
    return self;
}

- (void)connect
{
    if (_running) return;
    _running = YES;
    _workerThread = [[NSThread alloc] initWithTarget:self selector:@selector(runSocketLoop) object:nil];
    [_workerThread start];
}

- (void)disconnect
{
    _running = NO;
    if (_sock >= 0) {
        close(_sock);
        _sock = -1;
    }
    _isConnected = NO;
}

- (void)runSocketLoop
{
    @autoreleasepool {
        struct sockaddr_in sin;
        memset(&sin, 0, sizeof(sin));
        sin.sin_family = AF_INET;
        sin.sin_port = htons((uint16_t)_peerItem.port);
        if (inet_pton(AF_INET, [_peerItem.ip UTF8String], &sin.sin_addr) <= 0) {
            [self handleDisconnectWithError:TRMakeError(TRErrorNetwork, @"Invalid IP address")];
            return;
        }

        _sock = socket(AF_INET, SOCK_STREAM, 0);
        if (_sock < 0) {
            [self handleDisconnectWithError:TRMakeError(TRErrorNetwork, @"Cannot create socket")];
            return;
        }

        // Set non-blocking for connect timeout
        int flags = fcntl(_sock, F_GETFL, 0);
        fcntl(_sock, F_SETFL, flags | O_NONBLOCK);

        int res = connect(_sock, (struct sockaddr *)&sin, sizeof(sin));
        if (res < 0 && errno != EINPROGRESS) {
            close(_sock);
            _sock = -1;
            [self handleDisconnectWithError:TRMakeError(TRErrorNetwork, @"Connect failed")];
            return;
        }

        struct pollfd pfd;
        pfd.fd = _sock;
        pfd.events = POLLOUT;
        int pollRes = poll(&pfd, 1, 4000); // 4 second connect timeout
        if (pollRes <= 0) {
            close(_sock);
            _sock = -1;
            [self handleDisconnectWithError:TRMakeError(TRErrorTimeout, @"Connect timeout")];
            return;
        }

        // Verify connect succeeded
        int err = 0;
        socklen_t errLen = sizeof(err);
        getsockopt(_sock, SOL_SOCKET, SO_ERROR, &err, &errLen);
        if (err != 0) {
            close(_sock);
            _sock = -1;
            [self handleDisconnectWithError:TRMakeError(TRErrorNetwork, @"Socket error")];
            return;
        }

        // Restore blocking mode for reliable I/O
        fcntl(_sock, F_SETFL, flags);
        int nosig = 1;
        setsockopt(_sock, SOL_SOCKET, SO_NOSIGPIPE, &nosig, sizeof(nosig));
        struct timeval tv;
        tv.tv_sec = 15;
        tv.tv_usec = 0;
        setsockopt(_sock, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        setsockopt(_sock, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

        // Connected!
        _isConnected = YES;

        // Send BitTorrent Handshake (68 bytes)
        unsigned char handshake[68];
        handshake[0] = 19;
        memcpy(handshake + 1, "BitTorrent protocol", 19);
        memset(handshake + 20, 0, 8);
        handshake[25] |= 0x10; // Extension protocol bit
        memcpy(handshake + 28, _torrent.infoHash.bytes, 20);
        memcpy(handshake + 48, [_myPeerId UTF8String], 20);

        if (write(_sock, handshake, 68) != 68) {
            close(_sock);
            _sock = -1;
            [self handleDisconnectWithError:TRMakeError(TRErrorNetwork, @"Handshake write failed")];
            return;
        }

        // Send Interested & Unchoke
        [self sendUnchoke];
        [self sendInterested];

        unsigned char buf[16384];
        while (_running) {
            pfd.fd = _sock;
            pfd.events = POLLIN;
            int pr = poll(&pfd, 1, 1000);
            if (pr < 0) {
                if (errno == EINTR) continue;
                break;
            }
            if (pr == 0) continue;

            ssize_t n = read(_sock, buf, sizeof(buf));
            if (n < 0) {
                if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
                TRLog(@"[PeerWire %@:%ld] read error: %s (%d)", _peerItem.ip, (long)_peerItem.port, strerror(errno), errno);
                break;
            }
            if (n == 0) {
                TRLog(@"[PeerWire %@:%ld] closed by remote peer", _peerItem.ip, (long)_peerItem.port);
                break;
            }

            [_readBuffer appendBytes:buf length:(NSUInteger)n];
            [self processIncomingBuffer];
        }

        close(_sock);
        _sock = -1;
        [self handleDisconnectWithError:nil];
    }
}

- (void)processIncomingBuffer
{
    // Handle handshake first (68 bytes)
    if (!_handshakeDone) {
        if (_readBuffer.length < 68) return;
        const unsigned char *b = _readBuffer.bytes;
        if (b[0] == 19 && memcmp(b + 1, "BitTorrent protocol", 19) == 0) {
            char pid[21];
            memcpy(pid, b + 48, 20);
            pid[20] = '\0';
            _peerItem.client = TRIdentifyClientFromPeerId(pid);
            if ((b[25] & 0x10) != 0) {
                _peerSupportsExtensions = YES;
                [self sendExtendedHandshake];
            }
            _handshakeDone = YES;
            [_readBuffer replaceBytesInRange:NSMakeRange(0, 68) withBytes:NULL length:0];
            TRLog(@"Handshake with peer %@ (%@) complete", _peerItem.ip, _peerItem.client ?: @"Unknown");
        } else {
            // Protocol violation
            close(_sock);
            _sock = -1;
            return;
        }
    }

    // Process normal messages: 4-byte length prefix + message ID (1 byte) + payload
    while (_readBuffer.length >= 4) {
        const unsigned char *b = _readBuffer.bytes;
        uint32_t msgLen = TRReadBigUInt32(b);

        if (msgLen == 0) {
            // Keep-alive
            [_readBuffer replaceBytesInRange:NSMakeRange(0, 4) withBytes:NULL length:0];
            continue;
        }

        if (_readBuffer.length < 4 + msgLen) {
            // Wait for full packet
            break;
        }

        unsigned char msgId = b[4];
        const unsigned char *payload = b + 5;
        NSUInteger payloadLen = msgLen - 1;

        [self handleMessageWithId:msgId payload:payload length:payloadLen];

        [_readBuffer replaceBytesInRange:NSMakeRange(0, 4 + msgLen) withBytes:NULL length:0];
    }
}

- (void)sendExtendedHandshake
{
    if (_sock < 0) return;
    // d1:md11:ut_metadatai1eee
    const char *payload = "d1:md11:ut_metadatai1eee";
    uint32_t pLen = (uint32_t)strlen(payload);
    uint32_t totalLen = 2 + pLen; // 1 byte msgId, 1 byte extId, payload
    unsigned char msg[totalLen + 4];
    uint32_t lenBE = OSSwapHostToBigInt32(totalLen);
    memcpy(msg, &lenBE, 4);
    msg[4] = 20; // Extended message ID
    msg[5] = 0;  // Extended handshake ID
    memcpy(msg + 6, payload, pLen);
    write(_sock, msg, totalLen + 4);
}

- (void)requestMetadataPiece:(NSUInteger)piece
{
    if (_sock < 0 || _peerUtMetadataId <= 0) return;
    NSString *reqStr = [NSString stringWithFormat:@"d8:msg_typei0e5:piecei%luee", (unsigned long)piece];
    NSData *reqData = [reqStr dataUsingEncoding:NSUTF8StringEncoding];
    uint32_t totalLen = 2 + (uint32_t)reqData.length;
    NSMutableData *packet = [NSMutableData dataWithCapacity:totalLen + 4];
    uint32_t lenBE = OSSwapHostToBigInt32(totalLen);
    [packet appendBytes:&lenBE length:4];
    uint8_t mId = 20;
    [packet appendBytes:&mId length:1];
    uint8_t extId = (uint8_t)_peerUtMetadataId;
    [packet appendBytes:&extId length:1];
    [packet appendData:reqData];
    write(_sock, packet.bytes, packet.length);
}

- (void)handleExtendedMessageWithId:(uint8_t)extId data:(NSData *)data
{
    if (extId == 0) {
        // Extended handshake
        NSError *err = nil;
        id decoded = [TRBencode decodeData:data error:&err];
        if ([decoded isKindOfClass:[NSDictionary class]]) {
            NSDictionary *dict = (NSDictionary *)decoded;
            NSDictionary *m = [dict objectForKey:@"m"];
            if ([m isKindOfClass:[NSDictionary class]]) {
                NSNumber *utMeta = [m objectForKey:@"ut_metadata"];
                if (utMeta) {
                    _peerUtMetadataId = [utMeta integerValue];
                }
            }
            NSNumber *metaSize = [dict objectForKey:@"metadata_size"];
            if (metaSize) {
                _peerMetadataSize = [metaSize unsignedIntegerValue];
            }
            if (!_torrent.hasMetadata && _peerUtMetadataId > 0) {
                [self requestMetadataPiece:0];
            }
        }
    } else if (extId == 1) {
        // ut_metadata response: bencoded dict followed by raw info bytes
        NSUInteger consumed = 0;
        NSError *decErr = nil;
        id headerObj = [TRBencode decodeData:data consumedBytes:&consumed error:&decErr];
        if ([headerObj isKindOfClass:[NSDictionary class]] && consumed > 0 && consumed <= data.length) {
            NSDictionary *dict = (NSDictionary *)headerObj;
            NSInteger msgType = [[dict objectForKey:@"msg_type"] integerValue];
            if (msgType == 1) { // 1 = data
                NSUInteger pIdx = [[dict objectForKey:@"piece"] unsignedIntegerValue];
                NSUInteger tSize = [[dict objectForKey:@"total_size"] unsignedIntegerValue];
                NSData *infoData = [data subdataWithRange:NSMakeRange(consumed, data.length - consumed)];
                if ([self.delegate respondsToSelector:@selector(peerWire:didReceiveMetadataPiece:totalSize:data:)]) {
                    TRMain(^{
                        [self.delegate peerWire:self didReceiveMetadataPiece:pIdx totalSize:tSize data:infoData];
                    });
                }
            }
        }
    }
}

- (void)handleMessageWithId:(unsigned char)msgId payload:(const unsigned char *)payload length:(NSUInteger)length
{
    switch (msgId) {
        case 0: // Choke
            _peerChoking = YES;
            _peerItem.flags = @"C";
            break;
        case 1: // Unchoke
            _peerChoking = NO;
            _peerItem.flags = @"D";
            TRLog(@"Peer %@:%ld unchoked! Requesting blocks...", _peerItem.ip, (long)_peerItem.port);
            if ([self.delegate respondsToSelector:@selector(peerWireDidUnchoke:)]) {
                TRMain(^{
                    [self.delegate peerWireDidUnchoke:self];
                });
            }
            break;
        case 2: // Interested
            _peerInterested = YES;
            break;
        case 3: // Not interested
            _peerInterested = NO;
            break;
        case 4: // Have
            if (length >= 4) {
                uint32_t pieceIdx = TRReadBigUInt32(payload);
                NSUInteger byteIdx = pieceIdx / 8;
                NSUInteger bitIdx = 7 - (pieceIdx % 8);
                if (!_bitfield) {
                    _bitfield = [NSMutableData dataWithLength:MAX((NSUInteger)1, byteIdx + 1)];
                } else if (_bitfield.length <= byteIdx) {
                    [_bitfield increaseLengthBy:(byteIdx + 1) - _bitfield.length];
                }
                uint8_t *bfBytes = (uint8_t *)_bitfield.mutableBytes;
                bfBytes[byteIdx] |= (1 << bitIdx);
                if ([self.delegate respondsToSelector:@selector(peerWire:didUpdateBitfield:)]) {
                    TRMain(^{
                        [self.delegate peerWire:self didUpdateBitfield:self->_bitfield];
                    });
                }
            }
            break;
        case 5: // Bitfield
            _bitfield = [NSMutableData dataWithBytes:payload length:length];
            if ([self.delegate respondsToSelector:@selector(peerWire:didUpdateBitfield:)]) {
                TRMain(^{
                    [self.delegate peerWire:self didUpdateBitfield:self->_bitfield];
                });
            }
            break;
        case 7: // Piece (4 bytes pieceIndex, 4 bytes begin, block data)
            if (length >= 8) {
                uint32_t pIdx = TRReadBigUInt32(payload);
                uint32_t pBegin = TRReadBigUInt32(payload + 4);
                NSData *blockData = [NSData dataWithBytes:payload + 8 length:length - 8];

                _peerItem.downloadSpeed = (double)blockData.length;
                _peerItem.lastActivity = [NSDate date];
                TRLog(@"[PeerWire %@:%ld] Received block piece=%u off=%u len=%lu", _peerItem.ip, (long)_peerItem.port, pIdx, pBegin, (unsigned long)blockData.length);

                if ([self.delegate respondsToSelector:@selector(peerWire:didReceiveBlockData:pieceIndex:offset:)]) {
                    TRMain(^{
                        [self.delegate peerWire:self didReceiveBlockData:blockData pieceIndex:pIdx offset:pBegin];
                    });
                }
            }
            break;
        case 14: // Have All (BEP 6)
            _peerHasAll = YES;
            TRLog(@"[PeerWire %@:%ld] Peer has all pieces", _peerItem.ip, (long)_peerItem.port);
            if ([self.delegate respondsToSelector:@selector(peerWire:didUpdateBitfield:)]) {
                TRMain(^{
                    [self.delegate peerWire:self didUpdateBitfield:nil];
                });
            }
            break;
        case 15: // Have None (BEP 6)
            _peerHasAll = NO;
            _bitfield = [NSMutableData data];
            TRLog(@"[PeerWire %@:%ld] Peer has no pieces", _peerItem.ip, (long)_peerItem.port);
            break;
        case 16: // Reject Request (BEP 6)
            if (length >= 12) {
                uint32_t rIdx = TRReadBigUInt32(payload);
                uint32_t rBeg = TRReadBigUInt32(payload + 4);
                uint32_t rLen = TRReadBigUInt32(payload + 8);
                TRLog(@"[PeerWire %@:%ld] Peer rejected request piece=%u off=%u len=%u", _peerItem.ip, (long)_peerItem.port, rIdx, rBeg, rLen);
            }
            break;
        case 20: // Extended Message (BEP 10)
            if (length >= 2) {
                uint8_t extId = payload[0];
                NSData *extPayload = [NSData dataWithBytes:payload + 1 length:length - 1];
                [self handleExtendedMessageWithId:extId data:extPayload];
            }
            break;
        default:
            break;
    }
}

- (void)sendInterested
{
    if (_sock < 0) return;
    unsigned char msg[5] = { 0, 0, 0, 1, 2 }; // len=1, id=2 (interested)
    write(_sock, msg, 5);
    _isInterested = YES;
}

- (void)sendNotInterested
{
    if (_sock < 0) return;
    unsigned char msg[5] = { 0, 0, 0, 1, 3 }; // len=1, id=3
    write(_sock, msg, 5);
    _isInterested = NO;
}

- (void)sendUnchoke
{
    if (_sock < 0) return;
    unsigned char msg[5] = { 0, 0, 0, 1, 1 }; // len=1, id=1 (unchoke)
    write(_sock, msg, 5);
}

- (void)requestBlockForPieceIndex:(NSUInteger)pieceIndex offset:(NSUInteger)offset length:(NSUInteger)length
{
    if (_sock < 0 || _peerChoking) return;
    unsigned char msg[17];
    uint32_t lenBE = OSSwapHostToBigInt32(13);
    uint8_t idReq = 6;
    uint32_t idxBE = OSSwapHostToBigInt32((uint32_t)pieceIndex);
    uint32_t offBE = OSSwapHostToBigInt32((uint32_t)offset);
    uint32_t blkLenBE = OSSwapHostToBigInt32((uint32_t)length);

    memcpy(msg, &lenBE, 4);
    msg[4] = idReq;
    memcpy(msg + 5, &idxBE, 4);
    memcpy(msg + 9, &offBE, 4);
    memcpy(msg + 13, &blkLenBE, 4);

    ssize_t w = write(_sock, msg, 17);
    TRLog(@"[PeerWire %@:%ld] Request piece=%lu off=%lu len=%lu -> write=%ld", _peerItem.ip, (long)_peerItem.port, (unsigned long)pieceIndex, (unsigned long)offset, (unsigned long)length, (long)w);
}

- (void)sendHavePiece:(NSUInteger)pieceIndex
{
    if (_sock < 0) return;
    unsigned char msg[9];
    uint32_t lenBE = OSSwapHostToBigInt32(5);
    uint8_t idHave = 4;
    uint32_t idxBE = OSSwapHostToBigInt32((uint32_t)pieceIndex);

    memcpy(msg, &lenBE, 4);
    msg[4] = idHave;
    memcpy(msg + 5, &idxBE, 4);

    write(_sock, msg, 9);
}

- (void)handleDisconnectWithError:(NSError *)error
{
    _isConnected = NO;
    _peerItem.downloadSpeed = 0.0;
    _peerItem.uploadSpeed = 0.0;
    if ([self.delegate respondsToSelector:@selector(peerWireDidDisconnect:error:)]) {
        TRMain(^{
            [self.delegate peerWireDidDisconnect:self error:error];
        });
    }
}

@end
