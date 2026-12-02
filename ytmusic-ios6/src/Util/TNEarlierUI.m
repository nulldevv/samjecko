#import "TNEarlierUI.h"
#import "TNModern.h"
#import <objc/runtime.h>
#import <dlfcn.h>
#import <sys/xattr.h>
// Availability exceptions here are paired with selector/class/symbol checks.
#pragma clang diagnostic ignored "-Wunguarded-availability"
static char TNCellClasses;
void TNRegisterCell(UITableView *table, Class cls, NSString *identifier) {
    NSMutableDictionary *classes=objc_getAssociatedObject(table,&TNCellClasses);
    if(!classes){classes=[NSMutableDictionary dictionary];objc_setAssociatedObject(table,&TNCellClasses,classes,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
    [classes setObject:cls forKey:identifier];
}
UITableViewCell *TNDequeueCell(UITableView *table, NSString *identifier) {
    UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:identifier];
    if(!cell){Class cls=[objc_getAssociatedObject(table,&TNCellClasses) objectForKey:identifier] ?: [UITableViewCell class];cell=[[cls alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];}
    return cell;
}
void TNMinimumScale(UILabel *label, CGFloat factor) {
    if([label respondsToSelector:@selector(setMinimumScaleFactor:)])label.minimumScaleFactor=factor;
    else label.minimumFontSize=label.font.pointSize*factor;
}
UIControl *TNInstallRefresh(UITableViewController *controller, UIColor *color, id target, SEL action) {
    Class cls=NSClassFromString(@"UIRefreshControl");
    if(!cls)return nil;
    UIControl *control=[[cls alloc] init];control.tintColor=color;[control addTarget:target action:action forControlEvents:UIControlEventValueChanged];
    [controller setValue:control forKey:@"refreshControl"];return control;
}
BOOL TNRefreshRefreshing(UIControl *control) { return control ? [[control valueForKey:@"refreshing"] boolValue] : NO; }
void TNEndRefresh(UIControl *control) { if(control)[(id)control endRefreshing]; }
void TNStylePlaceholder(UISearchBar *bar, UIColor *color) {
    UITextField *field=TNModernSearchBarTextField(bar);
    if([field respondsToSelector:@selector(setAttributedPlaceholder:)])field.attributedPlaceholder=[[NSAttributedString alloc] initWithString:bar.placeholder ?: @"" attributes:@{NSForegroundColorAttributeName:color}];
}
void TNExcludeFromBackup(NSString *path) {
    NSString * __unsafe_unretained *key=(NSString * __unsafe_unretained *)dlsym(RTLD_DEFAULT,"NSURLIsExcludedFromBackupKey");
    if(key && *key)[[NSURL fileURLWithPath:path] setResourceValue:@YES forKey:*key error:NULL];
    else {unsigned char yes=1;setxattr(path.fileSystemRepresentation,"com.apple.MobileBackup",&yes,1,0,0);}
}

UIImage *TNStretchImage(UIImage *image, UIEdgeInsets insets) {
    if([image respondsToSelector:@selector(resizableImageWithCapInsets:resizingMode:)])return [image resizableImageWithCapInsets:insets resizingMode:UIImageResizingModeStretch];
    return [image resizableImageWithCapInsets:insets];
}
void TNStyleVolume(MPVolumeView *view, UIImage *minimum, UIImage *maximum, UIImage *thumb) {
    if([view respondsToSelector:@selector(setVolumeThumbImage:forState:)]) {
        [view setMinimumVolumeSliderImage:minimum forState:UIControlStateNormal];[view setMaximumVolumeSliderImage:maximum forState:UIControlStateNormal];[view setVolumeThumbImage:thumb forState:UIControlStateNormal];
    } else for(UIView *child in view.subviews)if([child isKindOfClass:[UISlider class]]) {
        UISlider *slider=(UISlider *)child;[slider setMinimumTrackImage:minimum forState:UIControlStateNormal];[slider setMaximumTrackImage:maximum forState:UIControlStateNormal];[slider setThumbImage:thumb forState:UIControlStateNormal];
    }
}
