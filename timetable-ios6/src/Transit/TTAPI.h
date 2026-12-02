#import <Foundation/Foundation.h>
#import <CoreLocation/CoreLocation.h>
#import "TNHTTP.h"
#import "TTModels.h"

// Client of Transitous (https://transitous.org), the open MOTIS router with timetables and real-time data of public
// transport all over the world. Completion blocks run on the main thread.
@interface TTAPI : NSObject

// Stops (and, when `includeAddresses`, addresses and places) matching the text, best first.
+ (TNHTTPTask *)searchPlaces:(NSString *)text near:(CLLocation *)location includeAddresses:(BOOL)includeAddresses
                  completion:(void (^)(NSArray *places, NSError *error))completion;

// Stops within a few hundred metres, nearest first.
+ (TNHTTPTask *)stopsNear:(CLLocation *)location completion:(void (^)(NSArray *places, NSError *error))completion;

// The next departures of a stop (all its platforms), with real-time delays where the operator provides them.
+ (TNHTTPTask *)departuresAt:(TTPlace *)stop count:(NSInteger)count date:(NSDate *)date
                  completion:(void (^)(NSArray *departures, NSError *error))completion;

// Journeys between two places. `date` nil means now.
+ (TNHTTPTask *)planFrom:(TTPlace *)from to:(TTPlace *)to date:(NSDate *)date arriveBy:(BOOL)arriveBy
              completion:(void (^)(NSArray *itineraries, NSError *error))completion;

// Detailed trip route with all intermediate stops for a given tripId.
+ (TNHTTPTask *)tripDetails:(NSString *)tripId
                 completion:(void (^)(TTLeg *tripLeg, NSError *error))completion;

@end
