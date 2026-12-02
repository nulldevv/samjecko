#import "ALCommon.h"
#import "ALCells.h"
#import "ALTheme.h"
#import "ALUtils.h"
#import "ALAudioPlayer.h"
@interface ALGridFixture : NSObject <UICollectionViewDataSource>
@end
@implementation ALGridFixture
- (NSInteger)collectionView:(UICollectionView *)grid numberOfItemsInSection:(NSInteger)section { return 40; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)grid cellForItemAtIndexPath:(NSIndexPath *)path { return [grid dequeueReusableCellWithReuseIdentifier:@"fixture" forIndexPath:path]; }
@end
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
@interface ALPSTFixture : NSObject <PSTCollectionViewDataSource>
@end
@implementation ALPSTFixture
- (NSInteger)collectionView:(PSTCollectionView *)grid numberOfItemsInSection:(NSInteger)section { return 80; }
- (PSTCollectionViewCell *)collectionView:(PSTCollectionView *)grid cellForItemAtIndexPath:(NSIndexPath *)path { return [grid dequeueReusableCellWithReuseIdentifier:@"fixture" forIndexPath:path]; }
@end
#endif
void ALCompatibilityAudit(void) {
    NSMutableDictionary *checks=[ALFoundationCompatibilityTest() mutableCopy];
    @try {
        unsigned char mapping[2]={0,1};ALAudioPlayer *audio=[[ALAudioPlayer alloc] init];checks[@"audioSessionSetup"]=@([audio startWithSampleRate:48000 channels:2 streams:1 coupledStreams:1 samplesPerFrame:240 mapping:mapping]);[audio stop];
        ALGridFixture *fixture=[[ALGridFixture alloc] init];UICollectionViewFlowLayout *layout=[[UICollectionViewFlowLayout alloc] init];layout.itemSize=[ALAppCell cellSizeForWidth:320];
        UICollectionView *grid=[[UICollectionView alloc] initWithFrame:CGRectMake(0,0,320,300) collectionViewLayout:layout];grid.dataSource=fixture;[grid registerClass:[ALAppCell class] forCellWithReuseIdentifier:@"fixture"];[grid reloadData];[grid layoutIfNeeded];
        checks[@"appGridNarrow"]=@(grid.visibleCells.count>0 && grid.contentSize.height>300);
        grid.frame=CGRectMake(0,0,768,500);layout.itemSize=[ALAppCell cellSizeForWidth:768];[layout invalidateLayout];[grid layoutIfNeeded];checks[@"appGridWide"]=@(grid.visibleCells.count>0 && grid.bounds.size.width==768);
        checks[@"appCellType"]=@([[grid.visibleCells firstObject] isKindOfClass:[ALAppCell class]]);
        checks[@"stretchableTheme"]=@([[ALTheme shared] backgroundColor]!=nil && ALStretchImage([[ALTheme shared] cardBackgroundImage],UIEdgeInsetsMake(1,1,1,1))!=nil);
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
        ALPSTFixture *oldFixture=[[ALPSTFixture alloc] init];PSTCollectionViewFlowLayout *oldLayout=[[PSTCollectionViewFlowLayout alloc] init];oldLayout.itemSize=CGSizeMake(50,30);PSTCollectionView *oldGrid=[[PSTCollectionView alloc] initWithFrame:CGRectMake(0,0,320,300) collectionViewLayout:oldLayout];oldGrid.dataSource=oldFixture;[oldGrid registerClass:[PSTCollectionViewCell class] forCellWithReuseIdentifier:@"fixture"];[oldGrid reloadData];[oldGrid layoutIfNeeded];checks[@"iOS5GridFallback"]=@(oldGrid.visibleCells.count>0 && oldGrid.contentSize.height>300);oldGrid.contentOffset=CGPointMake(0,200);[oldGrid layoutIfNeeded];checks[@"iOS5GridScroll"]=@(oldGrid.contentOffset.y==200 && oldGrid.visibleCells.count>0);
#endif
    } @catch(NSException *exception) {checks[@"exception"]=@NO;}
    [[ALUtils JSONDataFromObject:checks] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"compat-audit.json"] atomically:YES];
}
