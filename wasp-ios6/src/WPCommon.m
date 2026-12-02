// WPCommon.m - Shared implementations for Wasp iOS 6.
#import "WPCommon.h"

NSString * const WPConnectionStateDidChangeNotification   = @"WPConnectionStateDidChangeNotification";
NSString * const WPPlayerStatusDidChangeNotification       = @"WPPlayerStatusDidChangeNotification";
NSString * const WPTrackDidChangeNotification              = @"WPTrackDidChangeNotification";
NSString * const WPCoverArtDidChangeNotification           = @"WPCoverArtDidChangeNotification";
NSString * const WPLyricsDidChangeNotification             = @"WPLyricsDidChangeNotification";
NSString * const WPQueueDidChangeNotification              = @"WPQueueDidChangeNotification";
NSString * const WPPlaylistsDidChangeNotification          = @"WPPlaylistsDidChangeNotification";
NSString * const WPDiscoveredServersDidChangeNotification  = @"WPDiscoveredServersDidChangeNotification";

NSString * const WPErrorDomain                             = @"com.ios6.wasp.ErrorDomain";
NSString * const WPSideBySideArtworkPreference             = @"WPSideBySideArtwork";

NSError *WPMakeError(NSInteger code, NSString *message)
{
    NSDictionary *userInfo = message ? @{ NSLocalizedDescriptionKey: message } : nil;
    return [NSError errorWithDomain:WPErrorDomain code:code userInfo:userInfo];
}
