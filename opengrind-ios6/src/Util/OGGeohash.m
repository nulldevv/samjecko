#import "OGGeohash.h"
#include <math.h>
#include <string.h>

static const char *kOGGeohashBase32 = "0123456789bcdefghjkmnpqrstuvwxyz";

@implementation OGGeohash

+ (NSString *)encodeLatitude:(double)lat longitude:(double)lon
{
    return [self encodeLatitude:lat longitude:lon precision:12];
}

+ (NSString *)encodeLatitude:(double)lat longitude:(double)lon precision:(NSUInteger)precision
{
    if (precision == 0) precision = 12;
    if (lat < -90.0) lat = -90.0;
    if (lat > 90.0) lat = 90.0;
    if (lon < -180.0) lon = -180.0;
    if (lon > 180.0) lon = 180.0;

    double latLo = -90.0, latHi = 90.0;
    double lonLo = -180.0, lonHi = 180.0;
    NSMutableString *hash = [NSMutableString stringWithCapacity:precision];
    int bits = 0, bit = 0;
    BOOL even = YES;

    while (hash.length < precision) {
        if (even) {
            double mid = (lonLo + lonHi) * 0.5;
            if (lon >= mid) {
                bits = (bits << 1) | 1;
                lonLo = mid;
            } else {
                bits = (bits << 1);
                lonHi = mid;
            }
        } else {
            double mid = (latLo + latHi) * 0.5;
            if (lat >= mid) {
                bits = (bits << 1) | 1;
                latLo = mid;
            } else {
                bits = (bits << 1);
                latHi = mid;
            }
        }
        even = !even;
        if (++bit == 5) {
            [hash appendFormat:@"%c", kOGGeohashBase32[bits & 31]];
            bits = 0;
            bit = 0;
        }
    }
    return hash;
}

+ (BOOL)decodeGeohash:(NSString *)geohash latitude:(double *)outLat longitude:(double *)outLon
{
    if (!geohash.length) return NO;
    double latLo = -90.0, latHi = 90.0;
    double lonLo = -180.0, lonHi = 180.0;
    BOOL even = YES;
    NSString *lower = [geohash lowercaseString];
    const char *s = [lower UTF8String];
    if (!s) return NO;

    for (size_t i = 0; s[i] != '\0'; i++) {
        const char *p = strchr(kOGGeohashBase32, s[i]);
        if (!p) return NO;
        int idx = (int)(p - kOGGeohashBase32);
        for (int b = 4; b >= 0; b--) {
            int bit = (idx >> b) & 1;
            if (even) {
                double mid = (lonLo + lonHi) * 0.5;
                if (bit) lonLo = mid;
                else lonHi = mid;
            } else {
                double mid = (latLo + latHi) * 0.5;
                if (bit) latLo = mid;
                else latHi = mid;
            }
            even = !even;
        }
    }
    if (outLat) *outLat = (latLo + latHi) * 0.5;
    if (outLon) *outLon = (lonLo + lonHi) * 0.5;
    return YES;
}

+ (NSString *)coarsenGeohash:(NSString *)geohash
{
    double lat = 0, lon = 0;
    if (![self decodeGeohash:geohash latitude:&lat longitude:&lon]) return geohash;
    double cLat = round(lat * 1000.0) / 1000.0;
    double cLon = round(lon * 1000.0) / 1000.0;
    return [self encodeLatitude:cLat longitude:cLon precision:12];
}

+ (double)distanceMetersFromLat1:(double)lat1 lon1:(double)lon1 lat2:(double)lat2 lon2:(double)lon2
{
    double r = 6371000.0;
    double dLat = (lat2 - lat1) * M_PI / 180.0;
    double dLon = (lon2 - lon1) * M_PI / 180.0;
    double a = sin(dLat * 0.5) * sin(dLat * 0.5) +
               cos(lat1 * M_PI / 180.0) * cos(lat2 * M_PI / 180.0) *
               sin(dLon * 0.5) * sin(dLon * 0.5);
    double c = 2.0 * atan2(sqrt(a), sqrt(1.0 - a));
    return r * c;
}

+ (NSString *)formatDistanceMeters:(double)meters imperial:(BOOL)imperial
{
    if (meters < 0) meters = 0;
    if (imperial) {
        double feet = meters * 3.28084;
        if (feet < 1000.0) return [NSString stringWithFormat:@"%.0f ft", fmax(feet, 10.0)];
        double miles = meters / 1609.344;
        if (miles < 10.0) return [NSString stringWithFormat:@"%.1f mi", miles];
        return [NSString stringWithFormat:@"%.0f mi", miles];
    }
    if (meters < 1000.0) return [NSString stringWithFormat:@"%.0f m", fmax(meters, 1.0)];
    double km = meters / 1000.0;
    if (km < 10.0) return [NSString stringWithFormat:@"%.1f km", km];
    return [NSString stringWithFormat:@"%.0f km", km];
}

@end
