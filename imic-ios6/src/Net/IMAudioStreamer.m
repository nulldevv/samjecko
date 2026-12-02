#import "IMAudioStreamer.h"
#import "IMCommon.h"
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <unistd.h>
#include <fcntl.h>
#include <signal.h>

// Protobuf varint helper for teamclouday/AndroidMic wire compatibility
static size_t IMPbWriteVarint(uint8_t *dst, uint32_t val) {
    size_t i = 0;
    while (val >= 0x80) {
        dst[i++] = (uint8_t)((val & 0x7F) | 0x80);
        val >>= 7;
    }
    dst[i++] = (uint8_t)(val & 0x7F);
    return i;
}

// Encodes AudioPacketMessage:
// field 1 (0x0A): bytes buffer
// field 2 (0x10): uint32 sample_rate
// field 3 (0x18): uint32 channel_count (1 = Mono)
// field 4 (0x20): uint32 audio_format (2 = ENCODING_PCM_16BIT)
static NSData *IMBuildAndroidMicAudioPacket(const void *pcmBytes, NSUInteger pcmLen, uint32_t sampleRate) {
    NSMutableData *body = [NSMutableData dataWithCapacity:pcmLen + 24];
    uint8_t hdr[16];
    size_t n = 0;
    hdr[n++] = 0x0A; // tag 1: bytes buffer
    n += IMPbWriteVarint(hdr + n, (uint32_t)pcmLen);
    [body appendBytes:hdr length:n];
    [body appendBytes:pcmBytes length:pcmLen];

    n = 0;
    hdr[n++] = 0x10; // tag 2: sample_rate
    n += IMPbWriteVarint(hdr + n, sampleRate);
    hdr[n++] = 0x18; // tag 3: channel_count = 1
    n += IMPbWriteVarint(hdr + n, 1);
    hdr[n++] = 0x20; // tag 4: audio_format = 2 (16-bit PCM)
    n += IMPbWriteVarint(hdr + n, 2);
    [body appendBytes:hdr length:n];
    return body;
}

// Encodes UDP MessageWrapper { AudioPacketMessageOrdered { uint32 sequence_number = 1; AudioPacketMessage audio_packet = 2; } = 1 }
static NSData *IMBuildAndroidMicUdpPacket(const void *pcmBytes, NSUInteger pcmLen, uint32_t sampleRate, uint32_t seqNum) {
    NSData *innerAudio = IMBuildAndroidMicAudioPacket(pcmBytes, pcmLen, sampleRate);
    NSMutableData *ordered = [NSMutableData dataWithCapacity:innerAudio.length + 16];
    uint8_t hdr[16];
    size_t n = 0;
    hdr[n++] = 0x08; // tag 1: sequence_number
    n += IMPbWriteVarint(hdr + n, seqNum);
    hdr[n++] = 0x12; // tag 2: audio_packet
    n += IMPbWriteVarint(hdr + n, (uint32_t)innerAudio.length);
    [ordered appendBytes:hdr length:n];
    [ordered appendData:innerAudio];

    NSMutableData *wrapper = [NSMutableData dataWithCapacity:ordered.length + 12];
    n = 0;
    hdr[n++] = 0x0A; // MessageWrapper tag 1: AudioPacketMessageOrdered
    n += IMPbWriteVarint(hdr + n, (uint32_t)ordered.length);
    uint32_t totalLenBE = htonl((uint32_t)(n + ordered.length));
    [wrapper appendBytes:&totalLenBE length:4];
    [wrapper appendBytes:hdr length:n];
    [wrapper appendData:ordered];
    return wrapper;
}

static NSData *IMBuildAndroidMicTcpPacket(const void *pcmBytes, NSUInteger pcmLen, uint32_t sampleRate) {
    NSData *innerAudio = IMBuildAndroidMicAudioPacket(pcmBytes, pcmLen, sampleRate);
    NSMutableData *framed = [NSMutableData dataWithCapacity:innerAudio.length + 4];
    uint32_t totalLenBE = htonl((uint32_t)innerAudio.length);
    [framed appendBytes:&totalLenBE length:4];
    [framed appendData:innerAudio];
    return framed;
}

@interface IMAudioStreamer () {
    int _sockfd;
    int _httpListenFd;
    int _httpClientFd;
    struct sockaddr_in _serverAddr;
    BOOL _isTCP;
    BOOL _isAndroidMic;
    uint32_t _seqNum;
}
@property (nonatomic, assign) BOOL isStreaming;
@property (nonatomic, assign) NSUInteger packetsSent;
@property (nonatomic, assign) NSUInteger bytesSent;
@end

@implementation IMAudioStreamer

+ (NSString *)localWiFiIPAddress {
    NSString *address = @"127.0.0.1";
    struct ifaddrs *interfaces = NULL;
    if (getifaddrs(&interfaces) == 0) {
        struct ifaddrs *temp = interfaces;
        while (temp != NULL) {
            if (temp->ifa_addr && temp->ifa_addr->sa_family == AF_INET) {
                NSString *ifName = [NSString stringWithUTF8String:temp->ifa_name];
                if ([ifName isEqualToString:@"en0"] || [ifName isEqualToString:@"en1"]) {
                    char buf[INET_ADDRSTRLEN];
                    if (inet_ntop(AF_INET, &((struct sockaddr_in *)temp->ifa_addr)->sin_addr, buf, sizeof(buf))) {
                        address = [NSString stringWithUTF8String:buf];
                        break;
                    }
                }
            }
            temp = temp->ifa_next;
        }
        freeifaddrs(interfaces);
    }
    return address;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        signal(SIGPIPE, SIG_IGN);
        _sockfd = -1;
        _httpListenFd = -1;
        _httpClientFd = -1;
        _isStreaming = NO;
        _packetsSent = 0;
        _bytesSent = 0;
        _sampleRate = IM_DEFAULT_SAMPLE_RATE;
        _protocolMode = IM_DEFAULT_PROTOCOL;
        _seqNum = 1;
    }
    return self;
}

- (void)dealloc {
    [self stopStreaming];
}

- (void)startLiveHttpWavServer {
    if (_httpListenFd >= 0) return;
    _httpListenFd = socket(AF_INET, SOCK_STREAM, 0);
    if (_httpListenFd < 0) return;

    int opt = 1;
    setsockopt(_httpListenFd, SOL_SOCKET, SO_REUSEADDR, &opt, sizeof(opt));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_ANY);
    addr.sin_port = htons(IM_HTTP_STREAM_PORT);

    if (bind(_httpListenFd, (struct sockaddr *)&addr, sizeof(addr)) < 0 || listen(_httpListenFd, 2) < 0) {
        close(_httpListenFd);
        _httpListenFd = -1;
        return;
    }

    int listenFd = _httpListenFd;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        while (self.isStreaming && self->_httpListenFd == listenFd) {
            struct sockaddr_in cliAddr;
            socklen_t cliLen = sizeof(cliAddr);
            int cfd = accept(listenFd, (struct sockaddr *)&cliAddr, &cliLen);
            if (cfd < 0) break;

            char reqBuf[512];
            recv(cfd, reqBuf, sizeof(reqBuf) - 1, 0);

            // Build infinite live WAV stream header (16-bit Mono PCM, zero disk writes)
            uint32_t sr = (uint32_t)(self.sampleRate > 0 ? self.sampleRate : 16000);
            uint32_t byteRate = sr * 2;
            uint16_t blockAlign = 2;
            uint16_t bitsPerSample = 16;
            uint16_t audioFormat = 1;
            uint16_t numChannels = 1;
            uint32_t dataChunkSize = 0x7FFFFFFF;
            uint32_t riffChunkSize = 0x7FFFFFFF;
            uint32_t fmtChunkSize = 16;

            uint8_t wavHdr[44];
            memcpy(wavHdr + 0, "RIFF", 4);
            memcpy(wavHdr + 4, &riffChunkSize, 4);
            memcpy(wavHdr + 8, "WAVEfmt ", 8);
            memcpy(wavHdr + 16, &fmtChunkSize, 4);
            memcpy(wavHdr + 20, &audioFormat, 2);
            memcpy(wavHdr + 22, &numChannels, 2);
            memcpy(wavHdr + 24, &sr, 4);
            memcpy(wavHdr + 28, &byteRate, 4);
            memcpy(wavHdr + 32, &blockAlign, 2);
            memcpy(wavHdr + 34, &bitsPerSample, 2);
            memcpy(wavHdr + 36, "data", 4);
            memcpy(wavHdr + 40, &dataChunkSize, 4);

            const char *httpResp =
                "HTTP/1.1 200 OK\r\n"
                "Content-Type: audio/wav\r\n"
                "Cache-Control: no-cache, no-store\r\n"
                "Connection: close\r\n\r\n";
            send(cfd, httpResp, strlen(httpResp), 0);
            send(cfd, wavHdr, sizeof(wavHdr), 0);

            if (self->_httpClientFd >= 0) {
                close(self->_httpClientFd);
            }
            self->_httpClientFd = cfd;
        }
    });
}

- (BOOL)startStreamingToHost:(NSString *)host port:(NSUInteger)port useTCP:(BOOL)useTCP error:(NSString **)error {
    NSString *proto = useTCP ? @"AndroidMic TCP" : @"AndroidMic UDP";
    return [self startStreamingToHost:host port:port protocol:proto sampleRate:self.sampleRate error:error];
}

- (BOOL)startStreamingToHost:(NSString *)host port:(NSUInteger)port protocol:(NSString *)protocol sampleRate:(NSUInteger)sampleRate error:(NSString **)error {
    [self stopStreaming];

    self.protocolMode = protocol ?: IM_DEFAULT_PROTOCOL;
    self.sampleRate = sampleRate > 0 ? sampleRate : IM_DEFAULT_SAMPLE_RATE;
    _seqNum = 1;
    _isTCP = ([self.protocolMode rangeOfString:@"TCP"].location != NSNotFound);
    _isAndroidMic = ([self.protocolMode rangeOfString:@"AndroidMic"].location != NSNotFound);

    memset(&_serverAddr, 0, sizeof(_serverAddr));
    _serverAddr.sin_family = AF_INET;
    _serverAddr.sin_port = htons((uint16_t)port);

    const char *hostCStr = [host UTF8String];
    if (inet_pton(AF_INET, hostCStr, &_serverAddr.sin_addr) <= 0) {
        if (error) {
            *error = [NSString stringWithFormat:@"Invalid host IP: %@", host];
        }
        return NO;
    }

    if (_isTCP) {
        _sockfd = socket(AF_INET, SOCK_STREAM, 0);
        if (_sockfd < 0) {
            if (error) *error = @"Cannot create TCP socket";
            return NO;
        }

        struct timeval tv;
        tv.tv_sec = 4;
        tv.tv_usec = 0;
        setsockopt(_sockfd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
        setsockopt(_sockfd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

        if (connect(_sockfd, (struct sockaddr *)&_serverAddr, sizeof(_serverAddr)) < 0) {
            close(_sockfd);
            _sockfd = -1;
            if (error) *error = [NSString stringWithFormat:@"Cannot connect to %@:%lu", host, (unsigned long)port];
            return NO;
        }

        if (_isAndroidMic) {
            // teamclouday/AndroidMic TCP handshake: send "AndroidMic1", expect "AndroidMic2"
            const char *check1 = "AndroidMic1";
            send(_sockfd, check1, strlen(check1), 0);
            char reply[16] = {0};
            recv(_sockfd, reply, 11, 0);
        }
    } else {
        _sockfd = socket(AF_INET, SOCK_DGRAM, 0);
        if (_sockfd < 0) {
            if (error) *error = @"Cannot create UDP socket";
            return NO;
        }

        int opt = 1;
        setsockopt(_sockfd, SOL_SOCKET, SO_BROADCAST, &opt, sizeof(opt));
        int bufSize = 65536;
        setsockopt(_sockfd, SOL_SOCKET, SO_SNDBUF, &bufSize, sizeof(bufSize));

        if (_isAndroidMic) {
            // teamclouday/AndroidMic UDP ConnectMessage: 4-byte BE length (2) + {0x12, 0x00}
            const uint8_t connectMsg[6] = {0x00, 0x00, 0x00, 0x02, 0x12, 0x00};
            sendto(_sockfd, connectMsg, sizeof(connectMsg), 0, (struct sockaddr *)&_serverAddr, sizeof(_serverAddr));
        }
    }

    self.isStreaming = YES;
    [self startLiveHttpWavServer];

    if ([self.delegate respondsToSelector:@selector(audioStreamerDidConnect)]) {
        [self.delegate audioStreamerDidConnect];
    }
    return YES;
}

- (void)sendAudioData:(const void *)bytes length:(NSUInteger)length {
    if (!_isStreaming || !bytes || length == 0) return;

    // Also forward live PCM to any connected HTTP WAV listener on port 8080
    if (_httpClientFd >= 0) {
        ssize_t w = send(_httpClientFd, bytes, length, 0);
        if (w <= 0) {
            close(_httpClientFd);
            _httpClientFd = -1;
        }
    }

    if (_sockfd < 0) return;

    ssize_t sent = 0;
    uint32_t sr = (uint32_t)(self.sampleRate > 0 ? self.sampleRate : 16000);

    if (_isAndroidMic) {
        if (_isTCP) {
            NSData *pkt = IMBuildAndroidMicTcpPacket(bytes, length, sr);
            sent = send(_sockfd, pkt.bytes, pkt.length, 0);
        } else {
            NSData *pkt = IMBuildAndroidMicUdpPacket(bytes, length, sr, _seqNum++);
            sent = sendto(_sockfd, pkt.bytes, pkt.length, 0, (struct sockaddr *)&_serverAddr, sizeof(_serverAddr));
        }
    } else {
        if (_isTCP) {
            sent = send(_sockfd, bytes, length, 0);
        } else {
            sent = sendto(_sockfd, bytes, length, 0, (struct sockaddr *)&_serverAddr, sizeof(_serverAddr));
        }
    }

    if (sent > 0) {
        _packetsSent++;
        _bytesSent += sent;
        if (_packetsSent % 20 == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if ([self.delegate respondsToSelector:@selector(audioStreamerDidUpdateStatsPackets:bytes:)]) {
                    [self.delegate audioStreamerDidUpdateStatsPackets:self.packetsSent bytes:self.bytesSent];
                }
            });
        }
    }
}

- (void)stopStreaming {
    self.isStreaming = NO;
    if (_sockfd >= 0) {
        close(_sockfd);
        _sockfd = -1;
    }
    if (_httpClientFd >= 0) {
        close(_httpClientFd);
        _httpClientFd = -1;
    }
    if (_httpListenFd >= 0) {
        close(_httpListenFd);
        _httpListenFd = -1;
    }
}

- (void)resetStats {
    _packetsSent = 0;
    _bytesSent = 0;
    if ([self.delegate respondsToSelector:@selector(audioStreamerDidUpdateStatsPackets:bytes:)]) {
        [self.delegate audioStreamerDidUpdateStatsPackets:0 bytes:0];
    }
}

@end
