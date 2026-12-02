#import "RDPost.h"
#import "NKNet.h"

#define RD_PREF_TOKEN @"RD_OAuth_Token"
#define RD_PREF_USER @"RD_Username"
#define RD_PREF_INSTANCE @"RD_Instance_URL"
#define RD_PREF_CLIENT_ID @"RD_Client_ID"

static NSString * const kArcticShiftBase = @"https://arctic-shift.photon-reddit.com";

@implementation RDPost

- (NSString *)formattedScore {
    if (self.score >= 1000) {
        return [NSString stringWithFormat:@"%.1fk", self.score / 1000.0];
    }
    return [NSString stringWithFormat:@"%ld", (long)self.score];
}

- (NSString *)formattedComments {
    if (self.numComments >= 1000) {
        return [NSString stringWithFormat:@"%.1fk", self.numComments / 1000.0];
    }
    return [NSString stringWithFormat:@"%ld", (long)self.numComments];
}

- (NSString *)timeAgo {
    NSTimeInterval diff = [[NSDate date] timeIntervalSince1970] - self.createdUtc;
    if (diff < 3600) {
        int m = (int)(diff / 60);
        return [NSString stringWithFormat:@"%dm", m > 0 ? m : 1];
    } else if (diff < 86400) {
        int h = (int)(diff / 3600);
        return [NSString stringWithFormat:@"%dh", h];
    } else {
        int d = (int)(diff / 86400);
        return [NSString stringWithFormat:@"%dd", d];
    }
}

@end

@implementation RDComment

- (NSString *)formattedScore {
    if (self.score >= 1000) {
        return [NSString stringWithFormat:@"%.1fk", self.score / 1000.0];
    }
    return [NSString stringWithFormat:@"%ld", (long)self.score];
}

- (NSString *)timeAgo {
    NSTimeInterval diff = [[NSDate date] timeIntervalSince1970] - self.createdUtc;
    if (diff < 3600) {
        int m = (int)(diff / 60);
        return [NSString stringWithFormat:@"%dm", m > 0 ? m : 1];
    } else if (diff < 86400) {
        int h = (int)(diff / 3600);
        return [NSString stringWithFormat:@"%dh", h];
    } else {
        int d = (int)(diff / 86400);
        return [NSString stringWithFormat:@"%dd", d];
    }
}

@end

@interface RDFeedStore ()
@property (nonatomic, strong, readwrite) NSMutableArray *savedPosts;
@end

@implementation RDFeedStore

+ (instancetype)sharedStore {
    static RDFeedStore *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[RDFeedStore alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
        NSString *savedInst = [defs stringForKey:RD_PREF_INSTANCE];
        if (!savedInst.length || [savedInst rangeOfString:@"redlib.cow.rip"].location != NSNotFound) {
            savedInst = kArcticShiftBase;
        }
        _instanceUrl = savedInst;
        _oauthToken = [defs stringForKey:RD_PREF_TOKEN] ?: @"";
        _username = [defs stringForKey:RD_PREF_USER] ?: @"";
        _clientId = [defs stringForKey:RD_PREF_CLIENT_ID] ?: @"";
        _isLoggedIn = (_oauthToken.length > 0);
        
        _savedPosts = [NSMutableArray array];
        
        _defaultSubreddits = @[
            @"LegacyJailbreak", @"VintageApple", @"apple", @"iphone", @"jailbreak",
            @"technology", @"AskReddit", @"gaming", @"todayilearned", @"science", @"news", @"pics"
        ];
        
        if (_isLoggedIn) {
            [self fetchUserProfileWithCompletion:nil];
        }
    }
    return self;
}

- (void)savePreferences {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setObject:self.instanceUrl ?: kArcticShiftBase forKey:RD_PREF_INSTANCE];
    [defs setObject:self.oauthToken ?: @"" forKey:RD_PREF_TOKEN];
    [defs setObject:self.username ?: @"" forKey:RD_PREF_USER];
    [defs setObject:self.clientId ?: @"" forKey:RD_PREF_CLIENT_ID];
    [defs synchronize];
}

- (void)loginWithBearerToken:(NSString *)token completion:(void (^)(BOOL success, NSString *message))completion {
    NSString *clean = [token stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (clean.length == 0) {
        if (completion) completion(NO, @"Token cannot be empty.");
        return;
    }
    self.oauthToken = clean;
    self.isLoggedIn = YES;
    [self savePreferences];
    
    [self fetchUserProfileWithCompletion:^(BOOL success, NSDictionary *userData) {
        if (success) {
            if (completion) completion(YES, [NSString stringWithFormat:@"Logged in as u/%@!", self.username]);
        } else {
            if (completion) completion(YES, @"Bearer token saved. Profile query pending.");
        }
    }];
}

- (void)loginWithClientId:(NSString *)clientId
             clientSecret:(NSString *)clientSecret
                 username:(NSString *)username
                 password:(NSString *)password
               completion:(void (^)(BOOL success, NSString *message))completion {
    if (!completion) return;
    
    NSString *cleanUser = [username stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *cleanCid = [clientId stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanUser.length == 0 || password.length == 0) {
        completion(NO, @"Please enter both username and password.");
        return;
    }
    
    if (cleanCid.length == 0) {
        cleanCid = @"DO_NOT_TRACK_THIS_DEVICE";
    }
    
    NSString *authStr = [NSString stringWithFormat:@"%@:%@", cleanCid, clientSecret ?: @""];
    NSString *base64Auth = NKBase64([authStr dataUsingEncoding:NSUTF8StringEncoding]);
    NSDictionary *headers = @{
        @"Authorization": [NSString stringWithFormat:@"Basic %@", base64Auth],
        @"User-Agent": [NSString stringWithFormat:@"ios:com.ios6.redditor:1.0 (by /u/%@)", cleanUser]
    };
    NSDictionary *fields = @{
        @"grant_type": @"password",
        @"username": cleanUser,
        @"password": password
    };
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKPostForm(@"https://www.reddit.com/api/v1/access_token", headers, fields);
        BOOL ok = NO;
        NSString *msg = nil;
        NSString *token = nil;
        
        if (r.status == 200) {
            id json = [r json];
            if ([json isKindOfClass:[NSDictionary class]]) {
                token = json[@"access_token"];
                if ([token isKindOfClass:[NSString class]] && token.length > 0) {
                    ok = YES;
                    msg = [NSString stringWithFormat:@"Logged in as u/%@!", cleanUser];
                } else {
                    msg = json[@"message"] ?: json[@"error"] ?: @"Authentication failed.";
                }
            }
        } else {
            msg = [NSString stringWithFormat:@"Server rejected credentials (HTTP %ld).", (long)r.status];
        }
        
        dispatch_async(dispatch_get_main_queue(), ^{
            if (ok && token.length > 0) {
                self.oauthToken = token;
                self.username = cleanUser;
                self.clientId = cleanCid;
                self.isLoggedIn = YES;
                [self savePreferences];
                [self fetchUserProfileWithCompletion:nil];
                completion(YES, msg);
            } else {
                completion(NO, msg);
            }
        });
    });
}

- (void)fetchUserProfileWithCompletion:(void (^)(BOOL success, NSDictionary *userData))completion {
    if (self.oauthToken.length == 0) {
        if (completion) completion(NO, nil);
        return;
    }
    
    NSDictionary *headers = @{
        @"Authorization": [NSString stringWithFormat:@"Bearer %@", self.oauthToken],
        @"User-Agent": [NSString stringWithFormat:@"ios:com.ios6.redditor:1.0 (by /u/%@)", self.username.length ? self.username : @"redditor"]
    };
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKGet(@"https://oauth.reddit.com/api/v1/me", headers);
        BOOL ok = NO;
        NSDictionary *userDict = nil;
        if (r.status == 200) {
            id json = [r json];
            if ([json isKindOfClass:[NSDictionary class]]) {
                userDict = json;
                self.username = userDict[@"name"] ?: self.username;
                self.linkKarma = [userDict[@"link_karma"] integerValue];
                self.commentKarma = [userDict[@"comment_karma"] integerValue];
                ok = YES;
                [self savePreferences];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(ok, userDict);
        });
    });
}

- (RDPost *)postFromDictionary:(NSDictionary *)d {
    if (![d isKindOfClass:[NSDictionary class]]) return nil;
    if ([d[@"data"] isKindOfClass:[NSDictionary class]]) {
        d = d[@"data"];
    }
    NSString *pid = d[@"id"];
    NSString *title = d[@"title"];
    if (![pid isKindOfClass:[NSString class]] || ![title isKindOfClass:[NSString class]] || title.length == 0) {
        return nil;
    }
    RDPost *p = [[RDPost alloc] init];
    p.postId = pid;
    p.title = title;
    p.author = [d[@"author"] isKindOfClass:[NSString class]] ? d[@"author"] : @"redditor";
    p.subreddit = [d[@"subreddit"] isKindOfClass:[NSString class]] ? d[@"subreddit"] : @"reddit";
    p.score = [d[@"score"] respondsToSelector:@selector(integerValue)] ? [d[@"score"] integerValue] : 1;
    p.numComments = [d[@"num_comments"] respondsToSelector:@selector(integerValue)] ? [d[@"num_comments"] integerValue] : 0;
    p.createdUtc = [d[@"created_utc"] respondsToSelector:@selector(doubleValue)] ? [d[@"created_utc"] doubleValue] : [[NSDate date] timeIntervalSince1970];
    p.selftext = [d[@"selftext"] isKindOfClass:[NSString class]] ? d[@"selftext"] : @"";
    p.url = [d[@"url"] isKindOfClass:[NSString class]] ? d[@"url"] : @"";
    p.thumbnail = [d[@"thumbnail"] isKindOfClass:[NSString class]] ? d[@"thumbnail"] : @"";
    p.domain = [d[@"domain"] isKindOfClass:[NSString class]] ? d[@"domain"] : @"";
    p.isSelf = [d[@"is_self"] respondsToSelector:@selector(boolValue)] ? [d[@"is_self"] boolValue] : (p.selftext.length > 0);
    p.isSaved = [self isPostSaved:p];
    return p;
}

- (NSArray *)parsePostsFromJSON:(id)json {
    NSMutableArray *results = [NSMutableArray array];
    if ([json isKindOfClass:[NSDictionary class]]) {
        id dataField = json[@"data"];
        if ([dataField isKindOfClass:[NSArray class]]) {
            // Arctic Shift format: {"data": [ {...post...}, ... ]}
            for (NSDictionary *item in (NSArray *)dataField) {
                RDPost *p = [self postFromDictionary:item];
                if (p) [results addObject:p];
            }
        } else if ([dataField isKindOfClass:[NSDictionary class]]) {
            // Reddit listing format: {"data": {"children": [ {"data": {...}}, ... ]}}
            NSArray *children = dataField[@"children"];
            if ([children isKindOfClass:[NSArray class]]) {
                for (NSDictionary *child in children) {
                    RDPost *p = [self postFromDictionary:child];
                    if (p) [results addObject:p];
                }
            }
        }
    }
    return results;
}

- (void)fetchPostsForSubreddit:(NSString *)sub sort:(NSString *)sort completion:(void (^)(NSArray *posts, NSError *error))completion {
    if (!completion) return;
    
    NSString *cleanSub = [sub stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([cleanSub hasPrefix:@"r/"]) cleanSub = [cleanSub substringFromIndex:2];
    if (cleanSub.length == 0) cleanSub = @"popular";
    NSString *cleanSort = sort.length > 0 ? [sort lowercaseString] : @"hot";
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSMutableArray *results = [NSMutableArray array];
        NSError *lastErr = nil;

        // 1. Try OAuth if logged in
        if (self.isLoggedIn && self.oauthToken.length > 0) {
            NSString *urlStr = [NSString stringWithFormat:@"https://oauth.reddit.com/r/%@/%@?limit=35", NKURLEncode(cleanSub), NKURLEncode(cleanSort)];
            NSDictionary *headers = @{
                @"Authorization": [NSString stringWithFormat:@"Bearer %@", self.oauthToken],
                @"User-Agent": [NSString stringWithFormat:@"ios:com.ios6.redditor:1.0 (by /u/%@)", self.username.length ? self.username : @"redditor"]
            };
            NKResponse *r = NKGet(urlStr, headers);
            if (r.status == 200) {
                [results addObjectsFromArray:[self parsePostsFromJSON:[r json]]];
            } else {
                lastErr = r.error;
            }
        }

        // 2. Arctic Shift API (works without login over TLS 1.2/1.3)
        if (results.count == 0) {
            BOOL isGlobal = ([cleanSub caseInsensitiveCompare:@"popular"] == NSOrderedSame ||
                             [cleanSub caseInsensitiveCompare:@"all"] == NSOrderedSame);
            NSString *urlStr = nil;
            if (isGlobal) {
                urlStr = [NSString stringWithFormat:@"%@/api/posts/search?sort=desc&limit=40", kArcticShiftBase];
            } else {
                urlStr = [NSString stringWithFormat:@"%@/api/posts/search?subreddit=%@&sort=desc&limit=40",
                          kArcticShiftBase, NKURLEncode(cleanSub)];
            }
            NKResponse *r = NKGet(urlStr, @{@"User-Agent": @"Redditor/1.0 (iOS 6.1.3)"});
            if (r.status == 200) {
                [results addObjectsFromArray:[self parsePostsFromJSON:[r json]]];
            } else {
                lastErr = r.error;
            }
        }

        // 3. Apply client-side sort for Hot / Top / New on Arctic Shift results
        if ([cleanSort isEqualToString:@"top"]) {
            [results sortUsingComparator:^NSComparisonResult(RDPost *a, RDPost *b) {
                if (a.score != b.score) return a.score > b.score ? NSOrderedAscending : NSOrderedDescending;
                return b.numComments - a.numComments;
            }];
        } else if ([cleanSort isEqualToString:@"hot"]) {
            [results sortUsingComparator:^NSComparisonResult(RDPost *a, RDPost *b) {
                NSInteger weightA = a.score + (a.numComments * 2);
                NSInteger weightB = b.score + (b.numComments * 2);
                if (weightA != weightB) return weightA > weightB ? NSOrderedAscending : NSOrderedDescending;
                return a.createdUtc > b.createdUtc ? NSOrderedAscending : NSOrderedDescending;
            }];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            completion(results, lastErr);
        });
    });
}

- (void)searchPostsWithQuery:(NSString *)query
                 inSubreddit:(NSString *)sub
                  completion:(void (^)(NSArray *posts, NSError *error))completion {
    if (!completion) return;
    NSString *cleanQuery = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanQuery.length == 0) {
        [self fetchPostsForSubreddit:sub sort:@"hot" completion:completion];
        return;
    }

    NSString *cleanSub = [sub stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([cleanSub hasPrefix:@"r/"]) cleanSub = [cleanSub substringFromIndex:2];
    BOOL isGlobal = (cleanSub.length == 0 ||
                     [cleanSub caseInsensitiveCompare:@"popular"] == NSOrderedSame ||
                     [cleanSub caseInsensitiveCompare:@"all"] == NSOrderedSame);

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSMutableArray *results = [NSMutableArray array];
        NSError *lastErr = nil;

        // 1. OAuth search if logged in
        if (self.isLoggedIn && self.oauthToken.length > 0) {
            NSString *urlStr = isGlobal
                ? [NSString stringWithFormat:@"https://oauth.reddit.com/search?q=%@&sort=relevance&limit=35", NKURLEncode(cleanQuery)]
                : [NSString stringWithFormat:@"https://oauth.reddit.com/r/%@/search?q=%@&restrict_sr=1&sort=relevance&limit=35",
                   NKURLEncode(cleanSub), NKURLEncode(cleanQuery)];
            NSDictionary *headers = @{
                @"Authorization": [NSString stringWithFormat:@"Bearer %@", self.oauthToken],
                @"User-Agent": [NSString stringWithFormat:@"ios:com.ios6.redditor:1.0 (by /u/%@)", self.username.length ? self.username : @"redditor"]
            };
            NKResponse *r = NKGet(urlStr, headers);
            if (r.status == 200) {
                [results addObjectsFromArray:[self parsePostsFromJSON:[r json]]];
            }
        }

        // 2. Unauthenticated search via Arctic Shift
        if (results.count == 0) {
            NSArray *rawTokens = [[cleanQuery lowercaseString] componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            NSMutableArray *keywords = [NSMutableArray array];
            for (NSString *tok in rawTokens) {
                if (tok.length > 0) [keywords addObject:tok];
            }
            NSString *firstKeyword = keywords.firstObject ?: [cleanQuery lowercaseString];

            NSMutableArray *candidateSubreddits = [NSMutableArray array];
            if (!isGlobal && cleanSub.length > 0) {
                [candidateSubreddits addObject:cleanSub];
            }

            // Discover subreddits matching the search query prefix
            NSString *subSearchUrl = [NSString stringWithFormat:@"%@/api/subreddits/search?subreddit_prefix=%@&limit=6",
                                      kArcticShiftBase, NKURLEncode(firstKeyword)];
            NKResponse *subResp = NKGet(subSearchUrl, @{@"User-Agent": @"Redditor/1.0 (iOS 6.1.3)"});
            if (subResp.status == 200) {
                id subJson = [subResp json];
                NSArray *subData = [subJson isKindOfClass:[NSDictionary class]] ? subJson[@"data"] : nil;
                if ([subData isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *sd in subData) {
                        NSString *sName = sd[@"display_name"] ?: sd[@"subreddit"];
                        if ([sName isKindOfClass:[NSString class]] && sName.length > 0 && ![candidateSubreddits containsObject:sName]) {
                            [candidateSubreddits addObject:sName];
                            if (candidateSubreddits.count >= 3) break;
                        }
                    }
                }
            }

            if (candidateSubreddits.count == 0) {
                [candidateSubreddits addObjectsFromArray:@[@"AskReddit", @"technology", @"apple"]];
            }

            NSMutableArray *allFetched = [NSMutableArray array];
            NSMutableSet *seenIds = [NSMutableSet set];

            for (NSString *targetSub in candidateSubreddits) {
                NSString *postsUrl = [NSString stringWithFormat:@"%@/api/posts/search?subreddit=%@&sort=desc&limit=100",
                                      kArcticShiftBase, NKURLEncode(targetSub)];
                NKResponse *pr = NKGet(postsUrl, @{@"User-Agent": @"Redditor/1.0 (iOS 6.1.3)"});
                if (pr.status == 200) {
                    NSArray *subPosts = [self parsePostsFromJSON:[pr json]];
                    for (RDPost *p in subPosts) {
                        if (p.postId && ![seenIds containsObject:p.postId]) {
                            [seenIds addObject:p.postId];
                            [allFetched addObject:p];
                        }
                    }
                } else {
                    lastErr = pr.error;
                }
            }

            // Filter by keywords in title, selftext, subreddit, or author
            NSMutableArray *exactMatches = [NSMutableArray array];
            NSMutableArray *partialMatches = [NSMutableArray array];

            for (RDPost *p in allFetched) {
                NSString *haystack = [[NSString stringWithFormat:@"%@ %@ %@ %@",
                                       p.title ?: @"", p.selftext ?: @"", p.subreddit ?: @"", p.author ?: @""] lowercaseString];
                NSInteger matchedCount = 0;
                for (NSString *kw in keywords) {
                    if ([haystack rangeOfString:kw].location != NSNotFound) {
                        matchedCount++;
                    }
                }
                if (matchedCount == (NSInteger)keywords.count) {
                    [exactMatches addObject:p];
                } else if (matchedCount > 0) {
                    [partialMatches addObject:p];
                }
            }

            [results addObjectsFromArray:exactMatches];
            for (RDPost *p in partialMatches) {
                if (results.count >= 40) break;
                [results addObject:p];
            }
            if (results.count == 0 && allFetched.count > 0 && isGlobal) {
                // If user searched a subreddit prefix and allFetched has posts from that subreddit
                NSRange slice = NSMakeRange(0, MIN((NSUInteger)30, allFetched.count));
                [results addObjectsFromArray:[allFetched subarrayWithRange:slice]];
            }
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            completion(results, lastErr);
        });
    });
}

- (void)searchSubredditsWithQuery:(NSString *)query
                       completion:(void (^)(NSArray *subreddits, NSError *error))completion {
    if (!completion) return;
    NSString *clean = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([clean hasPrefix:@"r/"]) clean = [clean substringFromIndex:2];
    if (clean.length == 0) {
        completion(self.defaultSubreddits, nil);
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *urlStr = [NSString stringWithFormat:@"%@/api/subreddits/search?subreddit_prefix=%@&limit=25",
                            kArcticShiftBase, NKURLEncode([clean lowercaseString])];
        NKResponse *r = NKGet(urlStr, @{@"User-Agent": @"Redditor/1.0 (iOS 6.1.3)"});
        NSMutableArray *names = [NSMutableArray array];
        if (r.status == 200) {
            id json = [r json];
            NSArray *data = [json isKindOfClass:[NSDictionary class]] ? json[@"data"] : nil;
            if ([data isKindOfClass:[NSArray class]]) {
                for (NSDictionary *d in data) {
                    if (![d isKindOfClass:[NSDictionary class]]) continue;
                    NSString *name = d[@"display_name"] ?: d[@"subreddit"];
                    if ([name isKindOfClass:[NSString class]] && name.length > 0 && ![names containsObject:name]) {
                        [names addObject:name];
                    }
                }
            }
        }
        if (names.count == 0) {
            for (NSString *def in self.defaultSubreddits) {
                if ([def rangeOfString:clean options:NSCaseInsensitiveSearch].location != NSNotFound) {
                    [names addObject:def];
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(names, r.error);
        });
    });
}

- (void)fetchCommentsForPost:(RDPost *)post completion:(void (^)(NSArray *comments, NSError *error))completion {
    if (!completion) return;
    if (!post.postId || post.postId.length == 0) {
        completion(@[], nil);
        return;
    }
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSMutableArray *results = [NSMutableArray array];
        NSError *lastErr = nil;

        if (self.isLoggedIn && self.oauthToken.length > 0) {
            NSString *urlStr = [NSString stringWithFormat:@"https://oauth.reddit.com/comments/%@?limit=50", NKURLEncode(post.postId)];
            NSDictionary *headers = @{
                @"Authorization": [NSString stringWithFormat:@"Bearer %@", self.oauthToken],
                @"User-Agent": [NSString stringWithFormat:@"ios:com.ios6.redditor:1.0 (by /u/%@)", self.username.length ? self.username : @"redditor"]
            };
            NKResponse *r = NKGet(urlStr, headers);
            if (r.status == 200) {
                id json = [r json];
                if ([json isKindOfClass:[NSArray class]] && [(NSArray *)json count] > 1) {
                    NSDictionary *commentListing = json[1];
                    NSArray *children = commentListing[@"data"][@"children"];
                    [self parseCommentsArray:children intoResults:results depth:0];
                }
            } else {
                lastErr = r.error;
            }
        }

        if (results.count == 0) {
            NSString *linkId = [post.postId hasPrefix:@"t3_"] ? post.postId : [NSString stringWithFormat:@"t3_%@", post.postId];
            NSString *urlStr = [NSString stringWithFormat:@"%@/api/comments/tree?link_id=%@&limit=60",
                                kArcticShiftBase, NKURLEncode(linkId)];
            NKResponse *r = NKGet(urlStr, @{@"User-Agent": @"Redditor/1.0 (iOS 6.1.3)"});
            if (r.status == 200) {
                id json = [r json];
                if ([json isKindOfClass:[NSDictionary class]]) {
                    NSArray *dataArr = json[@"data"];
                    [self parseCommentsArray:dataArr intoResults:results depth:0];
                }
            } else {
                lastErr = r.error;
            }
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            completion(results, lastErr);
        });
    });
}

- (void)parseCommentsArray:(NSArray *)children intoResults:(NSMutableArray *)results depth:(NSInteger)depth {
    if (![children isKindOfClass:[NSArray class]]) return;
    
    for (NSDictionary *child in children) {
        if (![child isKindOfClass:[NSDictionary class]]) continue;
        NSDictionary *d = [child[@"data"] isKindOfClass:[NSDictionary class]] ? child[@"data"] : child;
        if (![d isKindOfClass:[NSDictionary class]]) continue;
        
        NSString *body = d[@"body"];
        if ([body isKindOfClass:[NSString class]] && body.length > 0 &&
            ![body isEqualToString:@"[removed]"] && ![body isEqualToString:@"[deleted]"]) {
            RDComment *c = [[RDComment alloc] init];
            c.commentId = [d[@"id"] isKindOfClass:[NSString class]] ? d[@"id"] : @"";
            c.author = [d[@"author"] isKindOfClass:[NSString class]] ? d[@"author"] : @"redditor";
            c.body = body;
            c.score = [d[@"score"] respondsToSelector:@selector(integerValue)] ? [d[@"score"] integerValue] : 1;
            c.depth = depth;
            c.createdUtc = [d[@"created_utc"] respondsToSelector:@selector(doubleValue)] ? [d[@"created_utc"] doubleValue] : [[NSDate date] timeIntervalSince1970];
            [results addObject:c];
        }
        
        id replies = d[@"replies"];
        if ([replies isKindOfClass:[NSDictionary class]]) {
            NSArray *replyChildren = replies[@"data"][@"children"];
            if ([replyChildren isKindOfClass:[NSArray class]]) {
                [self parseCommentsArray:replyChildren intoResults:results depth:depth + 1];
            }
        } else if ([replies isKindOfClass:[NSArray class]]) {
            [self parseCommentsArray:(NSArray *)replies intoResults:results depth:depth + 1];
        }
    }
}

- (void)votePost:(RDPost *)post direction:(NSInteger)dir completion:(void (^)(BOOL success))completion {
    post.voteState = dir;
    post.score += dir;
    
    if (self.isLoggedIn && self.oauthToken.length > 0 && post.postId.length > 0) {
        NSDictionary *headers = @{
            @"Authorization": [NSString stringWithFormat:@"Bearer %@", self.oauthToken],
            @"User-Agent": [NSString stringWithFormat:@"ios:com.ios6.redditor:1.0 (by /u/%@)", self.username.length ? self.username : @"redditor"]
        };
        NSDictionary *fields = @{
            @"id": [NSString stringWithFormat:@"t3_%@", post.postId],
            @"dir": [NSString stringWithFormat:@"%ld", (long)dir]
        };
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            NKPostForm(@"https://oauth.reddit.com/api/vote", headers, fields);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(YES);
            });
        });
    } else {
        if (completion) completion(YES);
    }
}

- (BOOL)isPostSaved:(RDPost *)post {
    if (!post.postId) return NO;
    for (RDPost *p in self.savedPosts) {
        if ([p.postId isEqualToString:post.postId]) return YES;
    }
    return NO;
}

- (void)toggleSavePost:(RDPost *)post {
    if (!post.postId) return;
    RDPost *found = nil;
    for (RDPost *p in self.savedPosts) {
        if ([p.postId isEqualToString:post.postId]) {
            found = p;
            break;
        }
    }
    if (found) {
        [self.savedPosts removeObject:found];
        post.isSaved = NO;
    } else {
        [self.savedPosts insertObject:post atIndex:0];
        post.isSaved = YES;
    }
}

- (void)logout {
    self.oauthToken = @"";
    self.username = @"";
    self.linkKarma = 0;
    self.commentKarma = 0;
    self.isLoggedIn = NO;
    [self savePreferences];
}

@end
