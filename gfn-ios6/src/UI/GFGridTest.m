#import "GFGridView.h"
#import "GFCommon.h"
@interface GFGridFixture : NSObject <GFGridDataSource,GFGridDelegate>
@property(nonatomic) NSInteger selected;
@end
@implementation GFGridFixture
- (NSInteger)collectionView:(GFGridView *)grid numberOfItemsInSection:(NSInteger)section {return 1000;}
- (GFGridCell *)collectionView:(GFGridView *)grid cellForItemAtIndexPath:(NSIndexPath *)path {return [grid dequeueReusableCellWithReuseIdentifier:@"test" forIndexPath:path];}
- (CGSize)collectionView:(GFGridView *)grid layout:(GFGridLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)path {return CGSizeMake(90,120);}
- (void)collectionView:(GFGridView *)grid didSelectItemAtIndexPath:(NSIndexPath *)path {self.selected=path.row;}
@end
NSDictionary *GFGridCompatibilityTest(void) {
    GFGridFixture *fixture=[GFGridFixture new];GFGridLayout *layout=[GFGridLayout new];layout.sectionInset=UIEdgeInsetsMake(10,10,10,10);layout.minimumInteritemSpacing=10;layout.minimumLineSpacing=10;
    GFGridView *grid=[[GFGridView alloc] initWithFrame:CGRectMake(0,0,320,480) collectionViewLayout:layout];grid.dataSource=fixture;grid.delegate=fixture;[grid registerClass:[GFGridCell class] forCellWithReuseIdentifier:@"test"];[grid reloadData];[grid layoutIfNeeded];
    NSArray *first=[grid.visibleCells copy];BOOL bounded=first.count>0 && first.count<40;
    grid.contentOffset=CGPointMake(0,10000);[grid setNeedsLayout];[grid layoutIfNeeded];NSArray *later=[grid.visibleCells copy];BOOL scrolled=later.count>0;for(GFGridCell *cell in later)if(cell.tag<200)scrolled=NO;
    BOOL reused=NO;for(id cell in later)if([first containsObject:cell])reused=YES;
    grid.frame=CGRectMake(0,0,768,1024);[layout invalidateLayout];[grid layoutIfNeeded];BOOL resized=grid.visibleCells.count>0 && grid.visibleCells.count<100;
    BOOL mapped=YES;for(GFGridCell *cell in grid.visibleCells)if([grid indexPathForCell:cell].row!=cell.tag)mapped=NO;
    BOOL within=YES;for(GFGridCell *cell in grid.visibleCells)if(CGRectGetMaxX(cell.frame)>768)within=NO;
    return @{@"largeCatalogVirtualized":@(bounded),@"scrollReusesCells":@(reused),@"scrollMapsLaterItems":@(scrolled),@"rotationLayoutBounded":@(resized),@"cellsMapToItems":@(mapped),@"columnsFitWidth":@(within)};
}
