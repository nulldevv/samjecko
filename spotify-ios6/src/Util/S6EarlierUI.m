#import "S6EarlierUI.h"
#import "S6Modern.h"
#import <objc/runtime.h>
#import <dlfcn.h>
#import <sys/xattr.h>
// Availability exceptions here are paired with selector/class/symbol checks.
#pragma clang diagnostic ignored "-Wunguarded-availability"
static char S6CellClasses;
void S6RegisterCell(UITableView *table, Class cls, NSString *identifier) {
    NSMutableDictionary *classes=objc_getAssociatedObject(table,&S6CellClasses);
    if(!classes){classes=[NSMutableDictionary dictionary];objc_setAssociatedObject(table,&S6CellClasses,classes,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
    [classes setObject:cls forKey:identifier];
}
UITableViewCell *S6DequeueCell(UITableView *table, NSString *identifier) {
    UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:identifier];
    if(!cell){Class cls=[objc_getAssociatedObject(table,&S6CellClasses) objectForKey:identifier] ?: [UITableViewCell class];cell=[[cls alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];}
    return cell;
}
void S6MinimumScale(UILabel *label, CGFloat factor) {
    if([label respondsToSelector:@selector(setMinimumScaleFactor:)])label.minimumScaleFactor=factor;
    else label.minimumFontSize=label.font.pointSize*factor;
}
UIControl *S6InstallRefresh(UITableViewController *controller, UIColor *color, id target, SEL action) {
    Class cls=NSClassFromString(@"UIRefreshControl");
    if(!cls)return nil;
    UIControl *control=[[cls alloc] init];control.tintColor=color;[control addTarget:target action:action forControlEvents:UIControlEventValueChanged];
    [controller setValue:control forKey:@"refreshControl"];return control;
}
BOOL S6RefreshRefreshing(UIControl *control) { return control ? [[control valueForKey:@"refreshing"] boolValue] : NO; }
void S6EndRefresh(UIControl *control) { if(control)[(id)control endRefreshing]; }
void S6StylePlaceholder(UISearchBar *bar, UIColor *color) {
    UITextField *field=S6ModernSearchBarTextField(bar);
    if([field respondsToSelector:@selector(setAttributedPlaceholder:)])field.attributedPlaceholder=[[NSAttributedString alloc] initWithString:bar.placeholder ?: @"" attributes:@{NSForegroundColorAttributeName:color}];
}
void S6ExcludeFromBackup(NSString *path) {
    NSString * __unsafe_unretained *key=(NSString * __unsafe_unretained *)dlsym(RTLD_DEFAULT,"NSURLIsExcludedFromBackupKey");
    if(key && *key)[[NSURL fileURLWithPath:path] setResourceValue:@YES forKey:*key error:NULL];
    else {unsigned char yes=1;setxattr(path.fileSystemRepresentation,"com.apple.MobileBackup",&yes,1,0,0);}
}

UIImage *S6StretchImage(UIImage *image, UIEdgeInsets insets) {
    if([image respondsToSelector:@selector(resizableImageWithCapInsets:resizingMode:)])return [image resizableImageWithCapInsets:insets resizingMode:UIImageResizingModeStretch];
    return [image resizableImageWithCapInsets:insets];
}
void S6StyleVolume(MPVolumeView *view, UIImage *minimum, UIImage *maximum, UIImage *thumb) {
    if([view respondsToSelector:@selector(setVolumeThumbImage:forState:)]) {
        [view setMinimumVolumeSliderImage:minimum forState:UIControlStateNormal];[view setMaximumVolumeSliderImage:maximum forState:UIControlStateNormal];[view setVolumeThumbImage:thumb forState:UIControlStateNormal];
    } else for(UIView *child in view.subviews)if([child isKindOfClass:[UISlider class]]) {
        UISlider *slider=(UISlider *)child;[slider setMinimumTrackImage:minimum forState:UIControlStateNormal];[slider setMaximumTrackImage:maximum forState:UIControlStateNormal];[slider setThumbImage:thumb forState:UIControlStateNormal];
    }
}
