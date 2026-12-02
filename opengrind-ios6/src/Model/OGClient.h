#import <Foundation/Foundation.h>
#import "OGModels.h"

@interface OGClient : NSObject

@property (nonatomic, readonly) BOOL webSocketConnected;
@property (nonatomic, strong) OGProfile *myProfile;

+ (instancetype)shared;

// Realtime WebSocket
- (void)connectWebSocket;
- (void)disconnectWebSocket;
- (BOOL)sendWSCommand:(NSString *)type payload:(NSDictionary *)payload;

// Grid & Location
- (void)fetchCascadeWithFilters:(OGGridFilters *)filters
                           page:(NSInteger)page
                     completion:(void (^)(NSArray *profiles, NSNumber *nextPage, NSError *error))completion;
- (void)searchProfilesQuery:(NSDictionary *)params
                 completion:(void (^)(NSArray *profiles, NSError *error))completion;
- (void)searchPlacesNamed:(NSString *)query
               completion:(void (^)(NSArray *places, NSError *error))completion;
- (void)setLocationLatitude:(double)lat
                  longitude:(double)lon
               locationName:(NSString *)name
                 completion:(void (^)(NSError *error))completion;
- (void)fetchAssignmentsWithCompletion:(void (^)(NSDictionary *assignments, NSError *error))completion;

// Profiles & Interactions
- (void)fetchProfileWithId:(long long)profileId
                completion:(void (^)(OGProfile *profile, NSError *error))completion;
- (void)fetchProfilesByIds:(NSArray *)profileIds
                completion:(void (^)(NSArray *profiles, NSError *error))completion;
- (void)fetchMyProfileWithCompletion:(void (^)(OGProfile *profile, NSError *error))completion;
- (void)updateMyProfileFields:(NSDictionary *)fields
                   completion:(void (^)(NSError *error))completion;
- (void)recordViewForProfileId:(long long)profileId completion:(void (^)(NSError *error))completion;
- (void)setFavorite:(BOOL)favorite
       forProfileId:(long long)profileId
         completion:(void (^)(NSError *error))completion;
- (void)blockProfileId:(long long)profileId completion:(void (^)(NSError *error))completion;
- (void)hideProfileId:(long long)profileId completion:(void (^)(NSError *error))completion;
- (void)sendTapType:(OGTapType)tapType
        toProfileId:(long long)profileId
         completion:(void (^)(NSError *error))completion;

// Inbox & Chat
- (void)fetchInboxPage:(NSInteger)page
            completion:(void (^)(NSArray *conversations, NSString *nextPageKey, NSError *error))completion;
- (void)fetchMessagesForConversationId:(NSString *)conversationId
                               pageKey:(NSString *)pageKey
                            completion:(void (^)(NSArray *messages, OGProfile *peerProfile, NSString *nextPageKey, NSError *error))completion;
- (void)sendMessageType:(NSString *)type
        targetProfileId:(long long)targetId
                   body:(NSDictionary *)body
       replyToMessageId:(NSString *)replyToId
           replyPreview:(NSDictionary *)replyPreview
             completion:(void (^)(OGMessage *message, NSError *error))completion;
- (void)markConversationRead:(NSString *)conversationId upToMessageId:(NSString *)messageId;
- (void)sendTypingStatusToProfileId:(long long)targetId;
- (void)reactToMessageId:(NSString *)messageId
          inConversation:(NSString *)conversationId
            reactionType:(NSInteger)reactionType
              completion:(void (^)(NSError *error))completion;
- (void)unsendMessageId:(NSString *)messageId
         inConversation:(NSString *)conversationId
             completion:(void (^)(NSError *error))completion;
- (void)deleteMessageId:(NSString *)messageId
         inConversation:(NSString *)conversationId
             completion:(void (^)(NSError *error))completion;
- (void)deleteConversationId:(NSString *)conversationId completion:(void (^)(NSError *error))completion;
- (void)setConversationId:(NSString *)conversationId pinned:(BOOL)pinned completion:(void (^)(NSError *error))completion;
- (void)setConversationId:(NSString *)conversationId muted:(BOOL)muted completion:(void (^)(NSError *error))completion;

// Taps & Views
- (void)fetchReceivedTapsWithCompletion:(void (^)(NSArray *items, NSError *error))completion;
- (void)fetchViewedMeWithCompletion:(void (^)(NSArray *items, NSError *error))completion;

// Albums & Uploads
- (void)fetchMyAlbumsWithCompletion:(void (^)(NSArray *albums, NSError *error))completion;
- (void)fetchSharedAlbumsWithCompletion:(void (^)(NSArray *albums, NSError *error))completion;
- (void)fetchAlbumDetail:(long long)albumId completion:(void (^)(OGAlbum *album, NSError *error))completion;
- (void)createAlbumNamed:(NSString *)name completion:(void (^)(OGAlbum *album, NSError *error))completion;
- (void)deleteAlbumId:(long long)albumId completion:(void (^)(NSError *error))completion;
- (void)shareAlbumId:(long long)albumId withProfileId:(long long)profileId completion:(void (^)(NSError *error))completion;

- (void)uploadChatPhotoData:(NSData *)jpegData
                 completion:(void (^)(NSString *mediaId, NSString *mediaHash, NSString *url, NSError *error))completion;
- (void)uploadProfilePhotoData:(NSData *)jpegData
                         width:(NSInteger)width
                        height:(NSInteger)height
                    completion:(void (^)(NSString *mediaHash, NSError *error))completion;
- (void)updateProfilePhotosPrimary:(NSString *)primaryHash
                         secondary:(NSArray *)secondaryHashes
                        completion:(void (^)(NSError *error))completion;

// Right Now Feed & Posts
- (void)fetchRightNowFeedSort:(NSString *)sort
                  hostingOnly:(BOOL)hostingOnly
                   completion:(void (^)(NSArray *posts, NSInteger viewerCount, NSError *error))completion;
- (void)fetchActiveRightNowPostWithCompletion:(void (^)(OGRightNowPost *post, NSError *error))completion;
- (void)fetchProfileRightNowPost:(long long)profileId
                      completion:(void (^)(OGRightNowPost *post, NSError *error))completion;
- (void)createRightNowPostText:(NSString *)text
                       hosting:(BOOL)hosting
                 shareLocation:(NSString *)shareLocation
                    completion:(void (^)(OGRightNowPost *post, NSError *error))completion;
- (void)updateRightNowPostId:(long long)postId
                        text:(NSString *)text
                     hosting:(BOOL)hosting
                  completion:(void (^)(NSError *error))completion;
- (void)endRightNowPostId:(long long)postId completion:(void (^)(NSError *error))completion;

// Blocked & Hidden Lists
- (void)fetchBlockedProfilesWithCompletion:(void (^)(NSArray *profiles, NSError *error))completion;
- (void)unblockProfileId:(long long)profileId completion:(void (^)(NSError *error))completion;
- (void)fetchHiddenProfilesWithCompletion:(void (^)(NSArray *profiles, NSError *error))completion;
- (void)unhideProfileId:(long long)profileId completion:(void (^)(NSError *error))completion;

// Favorite Notes & Safety Reports
- (void)fetchFavoriteNoteForProfileId:(long long)profileId
                           completion:(void (^)(NSString *notes, NSString *phoneNumber, NSError *error))completion;
- (void)saveFavoriteNoteForProfileId:(long long)profileId
                               notes:(NSString *)notes
                         phoneNumber:(NSString *)phoneNumber
                          completion:(void (^)(NSError *error))completion;
- (void)deleteFavoriteNoteForProfileId:(long long)profileId completion:(void (^)(NSError *error))completion;
- (void)reportProfileId:(long long)profileId
                 reason:(NSString *)reason
                comment:(NSString *)comment
               location:(NSString *)location
             completion:(void (^)(NSError *error))completion;
- (void)reportRightNowPostId:(long long)postId
                   profileId:(long long)profileId
                      reason:(NSString *)reason
                     comment:(NSString *)comment
                  completion:(void (^)(NSError *error))completion;

// Account Preferences
- (void)fetchAccountPreferencesWithCompletion:(void (^)(OGAccountPreferences *prefs, NSError *error))completion;
- (void)updateAccountPreferences:(NSDictionary *)settingsPatch completion:(void (^)(NSError *error))completion;

// Full Album Operations
- (void)renameAlbumId:(long long)albumId name:(NSString *)name completion:(void (^)(NSError *error))completion;
- (void)unshareAlbumId:(long long)albumId fromProfileId:(long long)profileId completion:(void (^)(NSError *error))completion;
- (void)deleteAlbumId:(long long)albumId contentId:(long long)contentId completion:(void (^)(NSError *error))completion;
- (void)addDrawerMediaId:(long long)mediaId toAlbumId:(long long)albumId completion:(void (^)(NSError *error))completion;

// Chat Drawer & GIPHY
- (void)fetchChatDrawerMediaWithCompletion:(void (^)(NSArray *drawerItems, NSError *error))completion;
- (void)deleteChatDrawerMediaId:(long long)mediaId completion:(void (^)(NSError *error))completion;
- (void)fetchTrendingGifsOffset:(NSInteger)offset completion:(void (^)(NSArray *gifs, NSError *error))completion;
- (void)searchGifsQuery:(NSString *)query offset:(NSInteger)offset completion:(void (^)(NSArray *gifs, NSError *error))completion;

@end
