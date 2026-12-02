#import "MBAppDelegate.h"
#import "MBLibraryViewController.h"
#import "MBManga.h"
#import "NKNet.h"

@implementation MBAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    NKSelfTestIfRequested(@"MangaBox", ^(void (^log)(NSString *line)) {
        __block MBManga *sampleManga = nil;
        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        [[MBMangaStore sharedStore] fetchPopularMangaWithCompletion:^(NSArray *mangaList, NSError *error) {
            sampleManga = mangaList.firstObject;
            log([NSString stringWithFormat:@"Popular Manga: count=%lu first='%@' cover='%@' err=%@",
                 (unsigned long)mangaList.count, sampleManga.title, sampleManga.coverUrl, error]);
            dispatch_semaphore_signal(sem);
        }];
        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)));

        dispatch_semaphore_t semSearch = dispatch_semaphore_create(0);
        [[MBMangaStore sharedStore] searchMangaWithTitle:@"Naruto" completion:^(NSArray *mangaList, NSError *error) {
            MBManga *m = mangaList.firstObject;
            if (!sampleManga) sampleManga = m;
            log([NSString stringWithFormat:@"Search 'Naruto': count=%lu first='%@' err=%@",
                 (unsigned long)mangaList.count, m.title, error]);
            dispatch_semaphore_signal(semSearch);
        }];
        dispatch_semaphore_wait(semSearch, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)));

        if (sampleManga) {
            __block MBChapter *sampleCh = nil;
            dispatch_semaphore_t semCh = dispatch_semaphore_create(0);
            [[MBMangaStore sharedStore] fetchChaptersForManga:sampleManga completion:^(NSArray *chapters, NSError *error) {
                sampleCh = chapters.firstObject;
                log([NSString stringWithFormat:@"Chapters for '%@': count=%lu first='%@' err=%@",
                     sampleManga.title, (unsigned long)chapters.count, sampleCh.title, error]);
                dispatch_semaphore_signal(semCh);
            }];
            dispatch_semaphore_wait(semCh, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)));

            if (sampleCh) {
                dispatch_semaphore_t semPages = dispatch_semaphore_create(0);
                [[MBMangaStore sharedStore] fetchPageURLsForChapter:sampleCh completion:^(NSArray *pageURLs, NSError *error) {
                    log([NSString stringWithFormat:@"Pages for '%@': count=%lu firstURL='%@' err=%@",
                         sampleCh.title, (unsigned long)pageURLs.count, pageURLs.firstObject, error]);
                    dispatch_semaphore_signal(semPages);
                }];
                dispatch_semaphore_wait(semPages, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)));
            }
        }
    });

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    
    MBLibraryViewController *libVC = [[MBLibraryViewController alloc] init];
    self.navigationController = [[UINavigationController alloc] initWithRootViewController:libVC];
    self.navigationController.navigationBar.tintColor = [UIColor colorWithRed:0.46 green:0.20 blue:0.64 alpha:1.0];
    
    self.window.rootViewController = self.navigationController;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
