#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, OGSessionKind) {
    OGSessionKindEmail = 0,
    OGSessionKindGoogle = 1,
    OGSessionKindFacebook = 2,
};

typedef NS_ENUM(NSInteger, OGTapType) {
    OGTapTypeFriendly = 0,
    OGTapTypeHot = 1,
    OGTapTypeLooking = 2,
};

@interface OGDeviceIdentity : NSObject
@property (nonatomic, copy) NSString *deviceId;         // 16 hex chars
@property (nonatomic, copy) NSString *advertisingId;    // UUID v4
@property (nonatomic, copy) NSString *os;               // e.g. "Android 14"
@property (nonatomic, copy) NSString *deviceModel;      // e.g. "Pixel 8"
@property (nonatomic, copy) NSString *manufacturer;     // e.g. "Google"
@property (nonatomic, copy) NSString *screenResolution; // e.g. "2400x1080"
@property (nonatomic, copy) NSString *totalRam;         // e.g. "8026152960"
@property (nonatomic, copy) NSString *buildId;          // e.g. "AP2A.240905.003"
@property (nonatomic, copy) NSString *timezone;         // e.g. "Europe/Prague"

+ (instancetype)generateRandom;
+ (instancetype)fromDictionary:(NSDictionary *)dict;
- (NSDictionary *)toDictionary;
- (NSString *)lDeviceInfoHeader;
- (NSString *)userAgentWithTier:(NSString *)tier;
@end

@interface OGProfile : NSObject
@property (nonatomic) long long profileId;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic) NSInteger age;
@property (nonatomic) BOOL showAge;
@property (nonatomic) double distanceMeters;
@property (nonatomic) BOOL hasDistance;
@property (nonatomic) BOOL showDistance;
@property (nonatomic, copy) NSString *primaryMediaHash;
@property (nonatomic, copy) NSString *primaryImageURL;
@property (nonatomic, strong) NSArray *mediaHashes; // NSString hashes
@property (nonatomic, copy) NSString *aboutMe;
@property (nonatomic) long long onlineUntilMs;
@property (nonatomic) long long lastOnlineMs;
@property (nonatomic) BOOL isOnline;
@property (nonatomic) BOOL isFavorite;
@property (nonatomic) BOOL isNew;
@property (nonatomic) BOOL isPartial;
@property (nonatomic) BOOL isVisiting;
@property (nonatomic) BOOL tapped;
@property (nonatomic) NSInteger tapType; // -1 if none
@property (nonatomic) NSInteger sexualPosition;
@property (nonatomic) NSInteger bodyType;
@property (nonatomic) NSInteger relationshipStatus;
@property (nonatomic) NSInteger ethnicity;
@property (nonatomic) NSInteger hivStatus;
@property (nonatomic) NSInteger acceptNSFWPics;
@property (nonatomic) double heightCm;
@property (nonatomic) double weightGrams;
@property (nonatomic, strong) NSArray *lookingFor; // NSNumber ints
@property (nonatomic, strong) NSArray *tribes;     // NSNumber ints
@property (nonatomic, strong) NSArray *meetAt;     // NSNumber ints
@property (nonatomic, strong) NSArray *healthPractices;
@property (nonatomic, strong) NSArray *profileTags;
@property (nonatomic, copy) NSString *rightNowStatus;
@property (nonatomic, copy) NSString *rightNowText;
@property (nonatomic, copy) NSString *instagramId;
@property (nonatomic, copy) NSString *twitterId;

+ (instancetype)fromCascadeItem:(NSDictionary *)item;
+ (instancetype)fromFullProfileDict:(NSDictionary *)dict;
- (NSString *)bestThumbURL;
- (NSString *)bestFullImageURL;
- (NSArray *)allFullImageURLs;

+ (NSString *)positionName:(NSInteger)posId;
+ (NSString *)bodyTypeName:(NSInteger)btId;
+ (NSString *)relationshipName:(NSInteger)relId;
+ (NSString *)ethnicityName:(NSInteger)ethId;
+ (NSString *)hivStatusName:(NSInteger)hivId;
+ (NSString *)lookingForName:(NSInteger)lfId;
+ (NSString *)tribeName:(NSInteger)tribeId;
+ (NSString *)meetAtName:(NSInteger)maId;
+ (NSArray *)allPositionIDs;
+ (NSArray *)allBodyTypeIDs;
+ (NSArray *)allRelationshipIDs;
+ (NSArray *)allEthnicityIDs;
+ (NSArray *)allHivStatusIDs;
+ (NSArray *)allTribeIDs;
+ (NSArray *)allLookingForIDs;
+ (NSArray *)allMeetAtIDs;
@end

@interface OGGridFilters : NSObject <NSCopying>
@property (nonatomic) BOOL onlineOnly;
@property (nonatomic) BOOL photoOnly;
@property (nonatomic) BOOL faceOnly;
@property (nonatomic) BOOL freshOnly;
@property (nonatomic) BOOL favoritesOnly;
@property (nonatomic) NSInteger ageMin; // 0 = unset
@property (nonatomic) NSInteger ageMax; // 0 = unset
@property (nonatomic, strong) NSMutableArray *positions; // NSNumber ints
@property (nonatomic, strong) NSMutableArray *tribes;
@property (nonatomic, strong) NSMutableArray *bodyTypes;
@property (nonatomic, strong) NSMutableArray *lookingFor;

- (BOOL)hasActiveFilters;
- (void)reset;
- (NSDictionary *)cascadeQueryParamsWithGeohash:(NSString *)geohash page:(NSInteger)page;
@end

@interface OGConversation : NSObject
@property (nonatomic, copy) NSString *conversationId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic) long long participantId;
@property (nonatomic, copy) NSString *participantMediaHash;
@property (nonatomic) long long onlineUntilMs;
@property (nonatomic) long long lastOnlineMs;
@property (nonatomic) double distanceMeters;
@property (nonatomic) BOOL hasDistance;
@property (nonatomic) NSInteger unreadCount;
@property (nonatomic) long long lastActivityTimestampMs;
@property (nonatomic, copy) NSString *previewText;
@property (nonatomic, copy) NSString *previewType;
@property (nonatomic) BOOL pinned;
@property (nonatomic) BOOL muted;
@property (nonatomic) BOOL favorite;

+ (instancetype)fromEntryDict:(NSDictionary *)dict;
- (BOOL)isParticipantOnline;
- (NSString *)avatarURL;
@end

@interface OGMessage : NSObject
@property (nonatomic, copy) NSString *messageId;
@property (nonatomic, copy) NSString *conversationId;
@property (nonatomic) long long senderId;
@property (nonatomic) long long timestampMs;
@property (nonatomic, copy) NSString *type; // Text, Image, ExpiringImage, Location, Album, Retract, etc.
@property (nonatomic, strong) NSDictionary *body;
@property (nonatomic) BOOL unsent;
@property (nonatomic, strong) NSArray *reactions; // @[@{@"profileId":..., @"reactionType":...}]
@property (nonatomic, strong) NSDictionary *replyPreview;

+ (instancetype)fromDict:(NSDictionary *)dict;
- (NSString *)displaySummary;
- (NSString *)imageMediaURL;
- (BOOL)hasCoordinatesLat:(double *)lat lon:(double *)lon;
+ (NSString *)displayReactionSymbol:(id)rawType;
@end

@interface OGTapItem : NSObject
@property (nonatomic) long long profileId;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *mediaHash;
@property (nonatomic) double distanceMeters;
@property (nonatomic) BOOL hasDistance;
@property (nonatomic) long long timestampMs;
@property (nonatomic) NSInteger tapType;
@property (nonatomic) BOOL isMutual;
@property (nonatomic) BOOL isOnline;
@property (nonatomic) BOOL isViewedItem; // YES for Viewed Me, NO for Taps

+ (instancetype)fromTapDict:(NSDictionary *)dict;
+ (instancetype)fromViewerDict:(NSDictionary *)dict;
- (NSString *)avatarURL;
@end

@interface OGAlbumContent : NSObject
@property (nonatomic) long long contentId;
@property (nonatomic, copy) NSString *contentType;
@property (nonatomic, copy) NSString *thumbUrl;
@property (nonatomic, copy) NSString *fullUrl;
@property (nonatomic) BOOL isVideo;
+ (instancetype)fromDict:(NSDictionary *)dict;
@end

@interface OGAlbum : NSObject
@property (nonatomic) long long albumId;
@property (nonatomic, copy) NSString *albumName;
@property (nonatomic) long long ownerProfileId;
@property (nonatomic, copy) NSString *ownerName;
@property (nonatomic, copy) NSString *coverUrl;
@property (nonatomic) NSInteger imageCount;
@property (nonatomic) NSInteger videoCount;
@property (nonatomic) NSInteger sharedCount;
@property (nonatomic) BOOL isMine;
@property (nonatomic) BOOL albumViewable;
@property (nonatomic, strong) NSArray *contents; // OGAlbumContent
+ (instancetype)fromMyAlbumDict:(NSDictionary *)dict;
+ (instancetype)fromSharedAlbumDict:(NSDictionary *)dict;
@end

@interface OGPlaceResult : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *address;
@property (nonatomic) double lat;
@property (nonatomic) double lon;
+ (instancetype)fromDict:(NSDictionary *)dict;
@end

@interface OGRightNowPost : NSObject
@property (nonatomic) long long postId;
@property (nonatomic) long long profileId;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *mediaHash;
@property (nonatomic, copy) NSString *text;
@property (nonatomic) double distanceMeters;
@property (nonatomic) BOOL hasDistance;
@property (nonatomic) BOOL hosting;
@property (nonatomic) long long postedMs;
@property (nonatomic) long long expirationMs;
@property (nonatomic) BOOL isOnline;
@property (nonatomic) BOOL isDiscreet;
@property (nonatomic) BOOL isLocked;
@property (nonatomic) BOOL isFavorite;
@property (nonatomic, copy) NSString *thumbnailUrl;
@property (nonatomic, copy) NSString *fullImageUrl;
@property (nonatomic) NSInteger age;
@property (nonatomic) double heightCm;
@property (nonatomic) double weightGrams;
@property (nonatomic) NSInteger sexualPosition;
@property (nonatomic, copy) NSString *postStatus;

+ (instancetype)fromFeedItem:(NSDictionary *)item;
+ (instancetype)fromPostDetailsDict:(NSDictionary *)dict;
- (NSString *)bestImageURL;
- (NSString *)avatarURL;
@end

@interface OGDrawerMedia : NSObject
@property (nonatomic) long long mediaId;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, copy) NSString *contentType;
@property (nonatomic) long long createdTs;
@property (nonatomic) BOOL used;
+ (instancetype)fromDict:(NSDictionary *)dict;
@end

@interface OGGiphyItem : NSObject
@property (nonatomic, copy) NSString *gifId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *tileUrl;
@property (nonatomic, copy) NSString *stillUrl;
@property (nonatomic, copy) NSString *animatedUrl;
@property (nonatomic) NSInteger width;
@property (nonatomic) NSInteger height;
+ (instancetype)fromDict:(NSDictionary *)dict;
- (NSDictionary *)messageBodyDict;
@end

@interface OGAccountPreferences : NSObject
@property (nonatomic) BOOL locationSearchOptOut;
@property (nonatomic) BOOL incognito;
@property (nonatomic) BOOL hideViewedMe;
@property (nonatomic) BOOL approximateDistance;
@property (nonatomic) BOOL viewRightNowNsfw;
+ (instancetype)fromDict:(NSDictionary *)dict;
@end
