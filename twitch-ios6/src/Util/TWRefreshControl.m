#import "TWRefreshControl.h"
#import <objc/runtime.h>
#import <objc/message.h>
static char TWRefreshKey;
@implementation TWRefreshControl {
    __weak UIScrollView *_scroll;
    UIActivityIndicatorView *_spinner;
    BOOL _refreshing;
    BOOL _armed;
}
+ (id)allocWithZone:(NSZone *)zone { Class native=NSClassFromString(@"UIRefreshControl");return native?[native allocWithZone:zone]:[super allocWithZone:zone]; }
+ (instancetype)earlierControl {return [[super allocWithZone:NULL] init];}
- (id)init { if((self=[super initWithFrame:CGRectMake(0,-52,320,52)])){_spinner=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];_spinner.hidesWhenStopped=NO;[self addSubview:_spinner];self.alpha=0;self.autoresizingMask=UIViewAutoresizingFlexibleWidth;}return self; }
- (BOOL)isRefreshing {return _refreshing;}
- (void)beginRefreshing {_refreshing=YES;self.alpha=1;[_spinner startAnimating];}
- (void)endRefreshing {_refreshing=NO;_armed=NO;[_spinner stopAnimating];self.alpha=0;}
- (void)detach {if(_scroll)[_scroll removeObserver:self forKeyPath:@"contentOffset"];_scroll=nil;}
- (void)willMoveToSuperview:(UIView *)newSuperview {[self detach];[super willMoveToSuperview:newSuperview];}
- (void)didMoveToSuperview {
    [super didMoveToSuperview];
    if([self.superview isKindOfClass:[UIScrollView class]]){_scroll=(UIScrollView *)self.superview;[_scroll addObserver:self forKeyPath:@"contentOffset" options:0 context:&TWRefreshKey];}
}
- (void)dealloc {[self detach];}
- (void)layoutSubviews {[super layoutSubviews];_spinner.center=CGPointMake(self.bounds.size.width/2,26);}
- (void)observeValueForKeyPath:(NSString *)key ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if(context!=&TWRefreshKey){[super observeValueForKeyPath:key ofObject:object change:change context:context];return;}
    CGFloat pull=-_scroll.contentOffset.y-_scroll.contentInset.top;
    self.frame=CGRectMake(0,-_scroll.contentInset.top-52,_scroll.bounds.size.width,52);
    if(_refreshing)return;
    self.alpha=MIN(1,MAX(0,pull/52));
    if(_scroll.dragging)_armed=pull>64;
    if(!_scroll.dragging && _armed){[self beginRefreshing];[self sendActionsForControlEvents:UIControlEventValueChanged];}
}
@end
@implementation UITableViewController (TWEarlierRefreshControl)
+ (void)load {
    Class cls=[UITableViewController class];
    if(!class_getInstanceMethod(cls,@selector(refreshControl))) {
        Method get=class_getInstanceMethod(cls,@selector(tw_refreshControl));
        Method set=class_getInstanceMethod(cls,@selector(tw_setRefreshControl:));
        class_addMethod(cls,@selector(refreshControl),method_getImplementation(get),method_getTypeEncoding(get));
        class_addMethod(cls,@selector(setRefreshControl:),method_getImplementation(set),method_getTypeEncoding(set));
    }
}
- (TWRefreshControl *)twRefreshControl {return ((id (*)(id,SEL))objc_msgSend)(self,@selector(refreshControl));}
- (void)setTwRefreshControl:(TWRefreshControl *)control {((void (*)(id,SEL,id))objc_msgSend)(self,@selector(setRefreshControl:),control);}
- (id)tw_refreshControl {return objc_getAssociatedObject(self,&TWRefreshKey);}
- (void)tw_setRefreshControl:(TWRefreshControl *)control {UIView *old=objc_getAssociatedObject(self,&TWRefreshKey);[old removeFromSuperview];objc_setAssociatedObject(self,&TWRefreshKey,control,OBJC_ASSOCIATION_RETAIN_NONATOMIC);if(control)[self.tableView addSubview:control];}
@end
UITableViewCell *TWDequeueTableCell(UITableView *table,NSString *identifier,Class cellClass) {
    return [table dequeueReusableCellWithIdentifier:identifier] ?: [[cellClass alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
}
