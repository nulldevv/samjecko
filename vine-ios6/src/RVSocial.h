#import <Foundation/Foundation.h>
@interface RVSocial : NSObject
+ (NSDictionary *)publishKind:(NSInteger)kind content:(NSString *)content tags:(NSArray *)tags error:(NSError **)error;
+ (NSArray *)events:(NSDictionary *)filter error:(NSError **)error;
+ (NSArray *)eventsFilters:(NSArray *)filters error:(NSError **)error;
+ (BOOL)follow:(NSString *)target enabled:(BOOL)enabled error:(NSError **)error;
+ (BOOL)updateProfile:(NSDictionary *)changes error:(NSError **)error;
+ (BOOL)deleteOwnEvent:(NSDictionary *)event error:(NSError **)error;
+ (NSDictionary *)interactionStates:(NSArray *)videos;
+ (NSArray *)localPublishedEvents;
+ (NSArray *)recentConfirmedEvents;
+ (NSSet *)confirmedDeletedIDs;
+ (BOOL)isFollowing:(NSString *)pubkey;
+ (NSDictionary *)currentProfile;
@end
