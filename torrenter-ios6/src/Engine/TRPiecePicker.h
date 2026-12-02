#import <Foundation/Foundation.h>
#import "TRTorrent.h"

@class TRPeerWire;

@interface TRPiecePicker : NSObject

+ (NSInteger)selectNextPieceIndexForTorrent:(TRTorrent *)torrent sequential:(BOOL)sequential inFlightPieces:(NSSet *)inFlight;
+ (NSInteger)selectNextPieceIndexForTorrent:(TRTorrent *)torrent sequential:(BOOL)sequential inFlightPieces:(NSSet *)inFlight peerWire:(TRPeerWire *)peerWire;

@end

