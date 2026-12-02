#import <Foundation/Foundation.h>

@interface TRSettings : NSObject

+ (instancetype)sharedSettings;

@property (nonatomic, assign) BOOL isDarkMode;
@property (nonatomic, copy) NSString *downloadPath;
@property (nonatomic, assign) NSInteger maxActiveDownloads;
@property (nonatomic, assign) NSInteger maxActiveUploads;
@property (nonatomic, assign) NSInteger maxDownloadSpeedKB; // 0 = unlimited
@property (nonatomic, assign) NSInteger maxUploadSpeedKB;   // 0 = unlimited
@property (nonatomic, assign) NSInteger listenPort;
@property (nonatomic, assign) BOOL wifiOnly;
@property (nonatomic, assign) BOOL onlyWhenCharging;
@property (nonatomic, assign) BOOL stopOnLowBattery;
@property (nonatomic, assign) BOOL backgroundAudioKeepalive;
@property (nonatomic, assign) BOOL localNotificationsEnabled;
@property (nonatomic, assign) BOOL sequentialDownloadDefault;
@property (nonatomic, assign) double seedRatioLimit;
@property (nonatomic, assign) BOOL stopWhenSeeded;

- (void)save;
- (void)load;

@end
