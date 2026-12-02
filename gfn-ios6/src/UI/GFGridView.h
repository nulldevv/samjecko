#import <UIKit/UIKit.h>
@class GFGridView, GFGridLayout, GFGridCell;
@protocol GFGridDataSource <NSObject>
- (NSInteger)collectionView:(GFGridView *)grid numberOfItemsInSection:(NSInteger)section;
- (GFGridCell *)collectionView:(GFGridView *)grid cellForItemAtIndexPath:(NSIndexPath *)path;
@end
@protocol GFGridDelegate <UIScrollViewDelegate>
- (CGSize)collectionView:(GFGridView *)grid layout:(GFGridLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)path;
- (void)collectionView:(GFGridView *)grid didSelectItemAtIndexPath:(NSIndexPath *)path;
@end
@interface GFGridLayout : NSObject
@property(nonatomic) UIEdgeInsets sectionInset;
@property(nonatomic) CGFloat minimumInteritemSpacing;
@property(nonatomic) CGFloat minimumLineSpacing;
- (void)invalidateLayout;
@end
@interface GFGridCell : UIView
@property(nonatomic,strong,readonly) UIView *contentView;
@property(nonatomic,strong) UIView *selectedBackgroundView;
@property(nonatomic) BOOL selected;
@property(nonatomic,copy) NSString *reuseIdentifier;
- (void)prepareForReuse;
@end
// Uniform, single-section, virtualized grid. No UICollectionView dependency, including on iOS 5.
@interface GFGridView : UIScrollView
@property(nonatomic,weak) id<GFGridDataSource> dataSource;
@property(nonatomic,weak) id<GFGridDelegate> delegate;
@property(nonatomic,strong,readonly) GFGridLayout *collectionViewLayout;
@property(nonatomic,readonly) NSArray *visibleCells;
- (instancetype)initWithFrame:(CGRect)frame collectionViewLayout:(GFGridLayout *)layout;
- (void)registerClass:(Class)cls forCellWithReuseIdentifier:(NSString *)identifier;
- (GFGridCell *)dequeueReusableCellWithReuseIdentifier:(NSString *)identifier forIndexPath:(NSIndexPath *)path;
- (void)reloadData;
- (NSIndexPath *)indexPathForCell:(GFGridCell *)cell;
- (void)deselectItemAtIndexPath:(NSIndexPath *)path animated:(BOOL)animated;
@end
