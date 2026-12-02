#import <Foundation/Foundation.h>
#import "TTModels.h"

extern NSString * const TTFavoritesDidChangeNotification;
extern NSString * const TTHistoryDidChangeNotification;

// Favourite stops and recent history, kept in NSUserDefaults.
@interface TTStore : NSObject
+ (NSArray *)favorites;                         // TTPlace, in the order they were added
+ (BOOL)isFavorite:(TTPlace *)place;
+ (BOOL)toggleFavorite:(TTPlace *)place;        // returns the new state

// Recent stops search history
+ (NSArray *)recentStops;                       // TTPlace (most recent first, max 10)
+ (void)addRecentStop:(TTPlace *)place;
+ (void)clearRecentStops;

// Recent journey searches
+ (NSArray *)recentJourneys;                    // Array of @{ @"from": dict, @"to": dict }
+ (void)addRecentJourneyFrom:(TTPlace *)from to:(TTPlace *)to;

// Offline cache for timetables & journeys (data saver)
+ (void)cacheData:(id)jsonObject forKey:(NSString *)key;
+ (id)cachedDataForKey:(NSString *)key maxAge:(NSTimeInterval)maxAge;

@end
