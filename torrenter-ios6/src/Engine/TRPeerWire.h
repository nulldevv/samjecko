#import <Foundation/Foundation.h>
#import "TRPeerItem.h"
#import "TRTorrent.h"

@class TRPeerWire;

@protocol TRPeerWireDelegate <NSObject>
- (void)peerWire:(TRPeerWire *)peerWire didReceiveBlockData:(NSData *)data pieceIndex:(NSUInteger)pieceIndex offset:(NSUInteger)offset;
- (void)peerWireDidDisconnect:(TRPeerWire *)peerWire error:(NSError *)error;
- (void)peerWire:(TRPeerWire *)peerWire didUpdateBitfield:(NSData *)bitfield;
- (void)peerWireDidUnchoke:(TRPeerWire *)peerWire;
- (void)peerWire:(TRPeerWire *)peerWire didReceiveMetadataPiece:(NSUInteger)piece totalSize:(NSUInteger)totalSize data:(NSData *)data;
@end

@interface TRPeerWire : NSObject

@property (nonatomic, weak) id<TRPeerWireDelegate> delegate;
@property (nonatomic, strong, readonly) TRPeerItem *peerItem;
@property (nonatomic, strong, readonly) TRTorrent *torrent;
@property (nonatomic, assign, readonly) BOOL isConnected;
@property (nonatomic, assign, readonly) BOOL isChoked;
@property (nonatomic, assign, readonly) BOOL isInterested;
@property (nonatomic, assign, readonly) BOOL peerChoking;
@property (nonatomic, assign, readonly) BOOL peerInterested;
@property (nonatomic, strong, readonly) NSData *bitfield;
@property (nonatomic, assign, readonly) BOOL peerHasAll;

- (BOOL)peerHasPiece:(NSUInteger)pieceIndex;

- (instancetype)initWithPeerItem:(TRPeerItem *)peerItem torrent:(TRTorrent *)torrent myPeerId:(NSString *)myPeerId;

- (void)connect;
- (void)disconnect;

- (void)sendInterested;
- (void)sendNotInterested;
- (void)sendUnchoke;
- (void)requestBlockForPieceIndex:(NSUInteger)pieceIndex offset:(NSUInteger)offset length:(NSUInteger)length;
- (void)sendHavePiece:(NSUInteger)pieceIndex;
- (void)requestMetadataPiece:(NSUInteger)piece;

@end
