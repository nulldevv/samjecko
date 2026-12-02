#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

// A stop, an address or a point of interest (Transitous / MOTIS "Place").
@interface TTPlace : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *stopId;      // nil for addresses and the current location
@property (nonatomic, copy) NSString *area;        // "Praha, CZ"
@property (nonatomic, copy) NSString *tz;          // "Europe/Prague"
@property (nonatomic, copy) NSArray *modes;
@property (nonatomic) double lat;
@property (nonatomic) double lon;
@property (nonatomic) double distance;             // metres from the user, 0 when unknown

+ (TTPlace *)placeFromGeocode:(NSDictionary *)dict;
+ (TTPlace *)placeFromStop:(NSDictionary *)dict;   // map/stops entries, stoptimes "place", leg ends
+ (TTPlace *)placeFromStored:(NSDictionary *)dict;
+ (TTPlace *)placeWithName:(NSString *)name lat:(double)lat lon:(double)lon;
- (NSDictionary *)storedDictionary;
- (BOOL)isStop;
- (NSString *)planParameter;                       // the stop id, else "lat,lon"
- (NSString *)modesText;                           // "Tram, Bus"
@end

@interface TTStopCall : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *stopId;
@property (nonatomic, copy) NSString *track;
@property (nonatomic, strong) NSDate *arrival;
@property (nonatomic, strong) NSDate *departure;
@property (nonatomic, strong) NSDate *scheduledArrival;
@property (nonatomic, strong) NSDate *scheduledDeparture;
@property (nonatomic) BOOL cancelled;
@property (nonatomic) BOOL realTime;
+ (TTStopCall *)callFromDictionary:(NSDictionary *)dict;
@end

// One departure of a stop board.
@interface TTDeparture : NSObject
@property (nonatomic, copy) NSString *route;       // "22", "R20", "U1"
@property (nonatomic, copy) NSString *headsign;
@property (nonatomic, copy) NSString *mode;
@property (nonatomic, copy) NSString *track;
@property (nonatomic, copy) NSString *agency;
@property (nonatomic, copy) NSString *tripId;
@property (nonatomic, strong) UIColor *color;
@property (nonatomic, strong) UIColor *textColor;
@property (nonatomic, strong) NSDate *scheduled;
@property (nonatomic, strong) NSDate *actual;
@property (nonatomic) BOOL realTime;
@property (nonatomic) BOOL cancelled;
+ (TTDeparture *)departureFromDictionary:(NSDictionary *)dict;
- (NSInteger)delayMinutes;
@end

// One leg of a journey (a ride or a walk).
@interface TTLeg : NSObject
@property (nonatomic, copy) NSString *mode;
@property (nonatomic, copy) NSString *route;
@property (nonatomic, copy) NSString *headsign;
@property (nonatomic, copy) NSString *agency;
@property (nonatomic, copy) NSString *tripId;
@property (nonatomic, copy) NSString *fromName;
@property (nonatomic, copy) NSString *toName;
@property (nonatomic, copy) NSString *fromTrack;
@property (nonatomic, copy) NSString *toTrack;
@property (nonatomic, copy) NSString *tz;
@property (nonatomic, strong) UIColor *color;
@property (nonatomic, strong) UIColor *textColor;
@property (nonatomic, strong) NSDate *start;
@property (nonatomic, strong) NSDate *end;
@property (nonatomic, strong) NSDate *scheduledStart;
@property (nonatomic, strong) NSDate *scheduledEnd;
@property (nonatomic) BOOL realTime;
@property (nonatomic) BOOL cancelled;
@property (nonatomic) NSInteger stops;             // intermediate stops count
@property (nonatomic, copy) NSArray *intermediateStopCalls; // TTStopCall array
@property (nonatomic) double distance;             // metres (walks)
@property (nonatomic) NSTimeInterval duration;
+ (TTLeg *)legFromDictionary:(NSDictionary *)dict;
- (BOOL)isWalk;
- (NSInteger)delayMinutes;
@end

@interface TTItinerary : NSObject
@property (nonatomic, strong) NSDate *start;
@property (nonatomic, strong) NSDate *end;
@property (nonatomic) NSTimeInterval duration;
@property (nonatomic) NSInteger transfers;
@property (nonatomic, copy) NSArray *legs;
@property (nonatomic, copy) NSString *tz;
+ (TTItinerary *)itineraryFromDictionary:(NSDictionary *)dict;
@end

// Formatting
NSString *TTTimeString(NSDate *date, NSString *tz);                // "21:31"
NSString *TTDayString(NSDate *date, NSString *tz);                 // "Mon 2 Nov"
NSString *TTDurationString(NSTimeInterval seconds);                // "1 h 05 min", "12 min"
NSString *TTDistanceString(double metres);                         // "450 m", "1.2 km"
NSString *TTModeName(NSString *mode);                              // "Tram"
UIColor *TTModeColor(NSString *mode);
NSString *TTDelayText(NSInteger minutes, BOOL cancelled, BOOL realTime, UIColor **color);
