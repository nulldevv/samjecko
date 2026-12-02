#import <Foundation/Foundation.h>

@interface TNSettings : NSObject

+ (void)registerDefaults;
+ (void)save;

// Network
+ (BOOL)verifyTLS;
+ (void)setVerifyTLS:(BOOL)value;
+ (NSString *)apiBaseURL;
+ (void)setApiBaseURL:(NSString *)url;

// Units & Location
+ (BOOL)useImperialUnits;
+ (void)setUseImperialUnits:(BOOL)value;
+ (double)lastLatitude;
+ (void)setLastLatitude:(double)lat;
+ (double)lastLongitude;
+ (void)setLastLongitude:(double)lon;
+ (NSString *)lastLocationName;
+ (void)setLastLocationName:(NSString *)name;

// Privacy & Bypasses
+ (BOOL)enableBypassGeohash;
+ (void)setEnableBypassGeohash:(BOOL)value;
+ (NSString *)bypassRegion; // @"honduras" or @"nigeria"
+ (void)setBypassRegion:(NSString *)region;
+ (BOOL)anonymousMode;
+ (void)setAnonymousMode:(BOOL)value; // suppresses sending profile view notifications where optional

// App Appearance & Demo
+ (BOOL)demoMode;
+ (void)setDemoMode:(BOOL)value;

@end
