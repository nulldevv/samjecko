#import "GFGridView.h"
#import "GFCommon.h"
@interface GFGridLayout ()
@property(nonatomic,weak) GFGridView *owner;
@end
@implementation GFGridLayout
- (void)invalidateLayout { [self.owner setNeedsLayout]; }
@end
@implementation GFGridCell
- (instancetype)initWithFrame:(CGRect)frame {
    if((self=[super initWithFrame:frame])) {_contentView=[[UIView alloc] initWithFrame:self.bounds];_contentView.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[self addSubview:_contentView];}return self;
}
- (void)setSelectedBackgroundView:(UIView *)view { [_selectedBackgroundView removeFromSuperview];_selectedBackgroundView=view;view.frame=self.bounds;view.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;view.hidden=!_selected;if(view)[self insertSubview:view atIndex:0]; }
- (void)setSelected:(BOOL)selected {_selected=selected;_selectedBackgroundView.hidden=!selected;}
- (void)prepareForReuse {self.selected=NO;}
@end
@implementation GFGridView {
    NSMutableDictionary *_classes,*_visible,*_pool;
    NSInteger _count;
    BOOL _layingOut;
}
@dynamic delegate;
- (id<GFGridDelegate>)delegate {return (id)[super delegate];}
- (void)setDelegate:(id<GFGridDelegate>)delegate {[super setDelegate:delegate];}
- (instancetype)initWithFrame:(CGRect)frame collectionViewLayout:(GFGridLayout *)layout {
    if((self=[super initWithFrame:frame])){_classes=[NSMutableDictionary dictionary];_visible=[NSMutableDictionary dictionary];_pool=[NSMutableDictionary dictionary];_collectionViewLayout=layout;layout.owner=self;}return self;
}
- (void)registerClass:(Class)cls forCellWithReuseIdentifier:(NSString *)identifier {[_classes setObject:cls forKey:identifier];}
- (GFGridCell *)dequeueReusableCellWithReuseIdentifier:(NSString *)identifier forIndexPath:(NSIndexPath *)path {
    NSMutableArray *pool=[_pool objectForKey:identifier];GFGridCell *cell=[pool lastObject];if(cell)[pool removeLastObject];
    else {Class cls=[_classes objectForKey:identifier] ?: [GFGridCell class];cell=[[cls alloc] initWithFrame:CGRectZero];cell.reuseIdentifier=identifier;[cell addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped:)]];}
    cell.tag=path.row;return cell;
}
- (void)recycle:(GFGridCell *)cell { [cell removeFromSuperview];[cell prepareForReuse];NSString *key=cell.reuseIdentifier ?: @"";NSMutableArray *pool=[_pool objectForKey:key];if(!pool){pool=[NSMutableArray array];[_pool setObject:pool forKey:key];}if(pool.count<80)[pool addObject:cell]; }
- (NSArray *)visibleCells {return [_visible allValues];}
- (void)reloadData {for(GFGridCell *cell in [_visible allValues])[self recycle:cell];[_visible removeAllObjects];_count=MAX(0,[self.dataSource collectionView:self numberOfItemsInSection:0]);[self setNeedsLayout];}
- (void)layoutSubviews {
    [super layoutSubviews];if(_layingOut)return;_layingOut=YES;
    @try {
        UIEdgeInsets inset=self.collectionViewLayout.sectionInset;CGFloat width=self.bounds.size.width;
        CGSize size=[self.delegate collectionView:self layout:self.collectionViewLayout sizeForItemAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
        if(width<=0 || size.width<=0 || size.height<=0)return;
        CGFloat gap=MAX(0,self.collectionViewLayout.minimumInteritemSpacing),rowGap=MAX(0,self.collectionViewLayout.minimumLineSpacing);
        NSInteger columns=MAX(1,(NSInteger)floor((width-inset.left-inset.right+gap)/(size.width+gap)));
        NSInteger rows=(_count+columns-1)/columns;
        self.contentSize=CGSizeMake(width,MAX(0,inset.top+inset.bottom+rows*(size.height+rowGap)-(rows?rowGap:0)));
        NSInteger startRow=MAX(0,(NSInteger)floor((self.bounds.origin.y-inset.top)/(size.height+rowGap))-1);
        NSInteger endRow=MAX(startRow,(NSInteger)ceil((CGRectGetMaxY(self.bounds)-inset.top)/(size.height+rowGap))+1);
        NSInteger start=MIN(_count,startRow*columns),end=MIN(_count,endRow*columns);
        for(NSNumber *key in [_visible allKeys])if(key.integerValue<start || key.integerValue>=end){[self recycle:[_visible objectForKey:key]];[_visible removeObjectForKey:key];}
        for(NSInteger i=start;i<end;i++) {
            GFGridCell *cell=[_visible objectForKey:@(i)];if(!cell){cell=[self.dataSource collectionView:self cellForItemAtIndexPath:[NSIndexPath indexPathForRow:i inSection:0]];if(!cell)continue;[_visible setObject:cell forKey:@(i)];[self addSubview:cell];}
            cell.frame=CGRectMake(inset.left+(i%columns)*(size.width+gap),inset.top+(i/columns)*(size.height+rowGap),size.width,size.height);
        }
    } @finally {_layingOut=NO;}
}
- (NSIndexPath *)indexPathForCell:(GFGridCell *)cell {return [self.visibleCells containsObject:cell]?[NSIndexPath indexPathForRow:cell.tag inSection:0]:nil;}
- (void)tapped:(UITapGestureRecognizer *)gesture {GFGridCell *cell=(id)gesture.view;NSIndexPath *path=[self indexPathForCell:cell];if(!path || path.row>=_count)return;cell.selected=YES;[self.delegate collectionView:self didSelectItemAtIndexPath:path];}
- (void)deselectItemAtIndexPath:(NSIndexPath *)path animated:(BOOL)animated {((GFGridCell *)[_visible objectForKey:@(path.row)]).selected=NO;}
@end
