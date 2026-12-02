#import "CWAppDelegate.h"
#import "CWTracksViewController.h"
#import "CWLibraryViewController.h"
#import "CWSettingsViewController.h"
#import "CWPlayerManager.h"
#import "CWTrack.h"
#import "CWIcons.h"
#import "NKNet.h"

@interface CWAppDelegate ()
@property (nonatomic, strong) UITabBarController *tabBarController;
@end

@implementation CWAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    NKSelfTestIfRequested(@"CloudWave", ^(void (^log)(NSString *line)) {
        __block NSArray *foundTracks = nil;
        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        [[CWMusicStore sharedStore] searchSoundCloudWithQuery:@"daft punk" completion:^(NSArray *tracks, NSError *error) {
            foundTracks = tracks;
            log([NSString stringWithFormat:@"Search 'daft punk': count=%lu err=%@", (unsigned long)tracks.count, error]);
            dispatch_semaphore_signal(sem);
        }];
        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)));

        CWTrack *mp3Track = nil;
        CWTrack *aacTrack = nil;
        for (CWTrack *t in foundTracks) {
            if (!mp3Track && [t.transcodingMimeType rangeOfString:@"mpeg"].location != NSNotFound) {
                mp3Track = t;
            }
            if (!aacTrack && [t.transcodingMimeType rangeOfString:@"mp4"].location != NSNotFound) {
                aacTrack = t;
            }
        }

        if (mp3Track) {
            dispatch_semaphore_t semMp3 = dispatch_semaphore_create(0);
            [[CWMusicStore sharedStore] fetchPlayableAudioForTrack:mp3Track initialReady:^(NSString *localFilePath, BOOL isPartial, NSError *error) {
                NSError *avErr = nil;
                AVAudioPlayer *ap = localFilePath ? [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:localFilePath] error:&avErr] : nil;
                BOOL ok = [ap prepareToPlay];
                log([NSString stringWithFormat:@"MP3 Track '%@' (%@): file=%@ prepare=%d dur=%.1fs avErr=%@",
                     mp3Track.title, mp3Track.transcodingProtocol, [localFilePath lastPathComponent], ok, ap.duration, avErr]);
                dispatch_semaphore_signal(semMp3);
            } fullReady:nil];
            dispatch_semaphore_wait(semMp3, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_SEC)));
        }

        if (aacTrack) {
            dispatch_semaphore_t semAac = dispatch_semaphore_create(0);
            [[CWMusicStore sharedStore] fetchPlayableAudioForTrack:aacTrack initialReady:^(NSString *localFilePath, BOOL isPartial, NSError *error) {
                NSError *avErr = nil;
                AVAudioPlayer *ap = localFilePath ? [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:localFilePath] error:&avErr] : nil;
                BOOL ok = [ap prepareToPlay];
                log([NSString stringWithFormat:@"AAC fMP4->ADTS Track '%@' (%@): file=%@ prepare=%d dur=%.1fs avErr=%@",
                     aacTrack.title, aacTrack.transcodingMimeType, [localFilePath lastPathComponent], ok, ap.duration, avErr]);
                dispatch_semaphore_signal(semAac);
            } fullReady:nil];
            dispatch_semaphore_wait(semAac, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(20 * NSEC_PER_SEC)));
        }
    });

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    
    UIColor *scOrange = [UIColor colorWithRed:0.95 green:0.33 blue:0.02 alpha:1.0];

    // Tab 1: Discover & Search
    CWTracksViewController *tracksVC = [[CWTracksViewController alloc] init];
    UINavigationController *navTracks = [[UINavigationController alloc] initWithRootViewController:tracksVC];
    navTracks.tabBarItem = [[UITabBarItem alloc] initWithTitle:NSLocalizedString(@"TAB_DISCOVER", nil) image:[CWIcons discoverTabIcon] tag:0];
    navTracks.navigationBar.tintColor = scOrange;
    
    // Tab 2: Library & Likes
    CWLibraryViewController *libVC = [[CWLibraryViewController alloc] init];
    UINavigationController *navLib = [[UINavigationController alloc] initWithRootViewController:libVC];
    navLib.tabBarItem = [[UITabBarItem alloc] initWithTitle:NSLocalizedString(@"TAB_LIBRARY", nil) image:[CWIcons libraryTabIcon] tag:1];
    navLib.navigationBar.tintColor = scOrange;
    
    // Tab 3: Account & Settings
    CWSettingsViewController *setVC = [[CWSettingsViewController alloc] init];
    UINavigationController *navSet = [[UINavigationController alloc] initWithRootViewController:setVC];
    navSet.tabBarItem = [[UITabBarItem alloc] initWithTitle:NSLocalizedString(@"TAB_PROFILE", nil) image:[CWIcons profileTabIcon] tag:2];
    navSet.navigationBar.tintColor = scOrange;
    
    self.tabBarController = [[UITabBarController alloc] init];
    self.tabBarController.viewControllers = @[navTracks, navLib, navSet];
    
    // Remote control events for lock screen & headphones
    [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
    
    self.window.rootViewController = self.tabBarController;
    [self.window makeKeyAndVisible];
    return YES;
}

- (void)remoteControlReceivedWithEvent:(UIEvent *)event {
    if (event.type == UIEventTypeRemoteControl) {
        CWPlayerManager *pm = [CWPlayerManager sharedManager];
        switch (event.subtype) {
            case UIEventSubtypeRemoteControlPlay:
            case UIEventSubtypeRemoteControlPause:
            case UIEventSubtypeRemoteControlTogglePlayPause:
                [pm togglePlayPause];
                break;
            case UIEventSubtypeRemoteControlNextTrack:
                [pm playNext];
                break;
            case UIEventSubtypeRemoteControlPreviousTrack:
                [pm playPrevious];
                break;
            case UIEventSubtypeRemoteControlStop:
                [pm stop];
                break;
            default:
                break;
        }
    }
}

@end
