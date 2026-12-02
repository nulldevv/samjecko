#import <Foundation/Foundation.h>

@interface CWTrack : NSObject

@property (nonatomic, copy) NSString *trackId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, assign) NSTimeInterval duration;
@property (nonatomic, copy) NSString *streamUrl;
@property (nonatomic, copy) NSString *genre;
@property (nonatomic, assign) NSInteger plays;
@property (nonatomic, copy) NSString *artworkUrl;
@property (nonatomic, copy) NSString *trackAuth;
@property (nonatomic, copy) NSString *transcodingUrl;
@property (nonatomic, copy) NSString *transcodingProtocol;
@property (nonatomic, copy) NSString *transcodingMimeType;
@property (nonatomic, strong) NSArray *allTranscodings;

- (NSString *)formattedDuration;
- (NSString *)formattedPlays;

@end

@interface CWMusicStore : NSObject

@property (nonatomic, strong, readonly) NSArray *featuredTracks;
@property (nonatomic, strong, readonly) NSArray *genres;
@property (nonatomic, strong, readonly) NSMutableArray *likedTracks;
@property (nonatomic, strong, readonly) NSMutableArray *historyTracks;
@property (nonatomic, copy) NSString *syncedUsername;

+ (instancetype)sharedStore;

- (void)searchSoundCloudWithQuery:(NSString *)query completion:(void (^)(NSArray *tracks, NSError *error))completion;
- (void)resolveStreamUrlForTrack:(CWTrack *)track completion:(void (^)(NSString *streamUrl, NSError *error))completion;
- (void)fetchPlayableAudioForTrack:(CWTrack *)track
                      initialReady:(void (^)(NSString *localFilePath, BOOL isPartial, NSError *error))initialReady
                     fullReady:(void (^)(NSString *localFilePath, NSError *error))fullReady;
- (void)fetchTrendingTracksForGenre:(NSString *)genre completion:(void (^)(NSArray *tracks, NSError *error))completion;
- (void)syncUserLikesForUsername:(NSString *)username completion:(void (^)(BOOL success, NSString *message, NSArray *tracks))completion;

- (BOOL)isTrackLiked:(CWTrack *)track;
- (void)toggleLikeTrack:(CWTrack *)track;
- (void)addToHistory:(CWTrack *)track;

@end
