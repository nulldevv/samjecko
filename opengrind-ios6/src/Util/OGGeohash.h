#import <Foundation/Foundation.h>

@interface OGGeohash : NSObject

+ (NSString *)encodeLatitude:(double)lat longitude:(double)lon precision:(NSUInteger)precision;
+ (NSString *)encodeLatitude:(double)lat longitude:(double)lon; // 12 chars
+ (BOOL)decodeGeohash:(NSString *)geohash latitude:(double *)outLat longitude:(double *)outLon;
+ (NSString *)coarsenGeohash:(NSString *)geohash; // matches src/lib/model/geohash.ts (1/1000 deg grid)

+ (double)distanceMetersFromLat1:(double)lat1 lon1:(double)lon1 lat2:(double)lat2 lon2:(double)lon2;
+ (NSString *)formatDistanceMeters:(double)meters imperial:(BOOL)imperial;

@end
