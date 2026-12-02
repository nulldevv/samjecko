#import <Foundation/Foundation.h>

@interface RDPost : NSObject

@property (nonatomic, copy) NSString *postId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *author;
@property (nonatomic, copy) NSString *subreddit;
@property (nonatomic, assign) NSInteger score;
@property (nonatomic, assign) NSInteger numComments;
@property (nonatomic, assign) NSTimeInterval createdUtc;
@property (nonatomic, copy) NSString *selftext;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, copy) NSString *thumbnail;
@property (nonatomic, copy) NSString *domain;
@property (nonatomic, assign) BOOL isSelf;
@property (nonatomic, assign) NSInteger voteState; // 1 = upvoted, -1 = downvoted, 0 = neutral
@property (nonatomic, assign) BOOL isSaved;

- (NSString *)formattedScore;
- (NSString *)formattedComments;
- (NSString *)timeAgo;

@end

@interface RDComment : NSObject

@property (nonatomic, copy) NSString *commentId;
@property (nonatomic, copy) NSString *author;
@property (nonatomic, copy) NSString *body;
@property (nonatomic, assign) NSInteger score;
@property (nonatomic, assign) NSInteger depth;
@property (nonatomic, assign) NSTimeInterval createdUtc;

- (NSString *)formattedScore;
- (NSString *)timeAgo;

@end

@interface RDFeedStore : NSObject

@property (nonatomic, copy) NSString *instanceUrl;
@property (nonatomic, copy) NSString *oauthToken;
@property (nonatomic, copy) NSString *clientId;
@property (nonatomic, copy) NSString *clientSecret;
@property (nonatomic, copy) NSString *username;
@property (nonatomic, assign) NSInteger linkKarma;
@property (nonatomic, assign) NSInteger commentKarma;
@property (nonatomic, assign) BOOL isLoggedIn;
@property (nonatomic, strong, readonly) NSMutableArray *savedPosts;
@property (nonatomic, readonly) NSArray *defaultSubreddits;

+ (instancetype)sharedStore;

- (void)loginWithClientId:(NSString *)clientId
             clientSecret:(NSString *)clientSecret
                 username:(NSString *)username
                 password:(NSString *)password
               completion:(void (^)(BOOL success, NSString *message))completion;

- (void)loginWithBearerToken:(NSString *)token
                  completion:(void (^)(BOOL success, NSString *message))completion;

- (void)savePreferences;

- (void)fetchUserProfileWithCompletion:(void (^)(BOOL success, NSDictionary *userData))completion;

- (void)fetchPostsForSubreddit:(NSString *)sub
                          sort:(NSString *)sort
                    completion:(void (^)(NSArray *posts, NSError *error))completion;

- (void)searchPostsWithQuery:(NSString *)query
                 inSubreddit:(NSString *)sub
                  completion:(void (^)(NSArray *posts, NSError *error))completion;

- (void)searchSubredditsWithQuery:(NSString *)query
                       completion:(void (^)(NSArray *subreddits, NSError *error))completion;

- (void)fetchCommentsForPost:(RDPost *)post
                  completion:(void (^)(NSArray *comments, NSError *error))completion;

- (void)votePost:(RDPost *)post direction:(NSInteger)dir completion:(void (^)(BOOL success))completion;
- (void)toggleSavePost:(RDPost *)post;
- (BOOL)isPostSaved:(RDPost *)post;
- (void)logout;

@end
