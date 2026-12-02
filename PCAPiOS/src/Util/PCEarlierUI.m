#import "PCEarlierUI.h"
#import "PCModern.h"
#import "RetroUIKit.h"
#import <objc/runtime.h>
#import <dlfcn.h>
#import <sys/xattr.h>

// Availability exceptions here are paired with selector/class/symbol checks.
#pragma clang diagnostic ignored "-Wunguarded-availability"

static char PCCellClasses;

void PCRegisterCell(UITableView *table, Class cls, NSString *identifier)
{
    NSMutableDictionary *classes = objc_getAssociatedObject(table, &PCCellClasses);
    if (!classes) {
        classes = [NSMutableDictionary dictionary];
        objc_setAssociatedObject(table, &PCCellClasses, classes, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [classes setObject:cls forKey:identifier];
}

UITableViewCell *PCDequeueCell(UITableView *table, NSString *identifier)
{
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:identifier];
    if (!cell) {
        Class cls = [objc_getAssociatedObject(table, &PCCellClasses) objectForKey:identifier] ?: [UITableViewCell class];
        cell = [[cls alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    }
    return cell;
}

void PCMinimumScale(UILabel *label, CGFloat factor)
{
    if ([label respondsToSelector:@selector(setMinimumScaleFactor:)]) label.minimumScaleFactor = factor;
    else label.minimumFontSize = label.font.pointSize * factor;
}

UIControl *PCInstallRefresh(UITableViewController *controller, UIColor *color, id target, SEL action)
{
    Class cls = NSClassFromString(@"UIRefreshControl");
    if (!cls) return nil;
    UIControl *control = [[cls alloc] init];
    control.tintColor = color;
    [control addTarget:target action:action forControlEvents:UIControlEventValueChanged];
    [controller setValue:control forKey:@"refreshControl"];
    return control;
}

BOOL PCRefreshRefreshing(UIControl *control)
{
    return control ? [[control valueForKey:@"refreshing"] boolValue] : NO;
}

void PCEndRefresh(UIControl *control)
{
    if (control && [control respondsToSelector:@selector(endRefreshing)]) {
        [(id)control endRefreshing];
    }
}

void PCStylePlaceholder(UISearchBar *bar, UIColor *color)
{
    UITextField *field = PCModernSearchBarTextField(bar);
    if ([field respondsToSelector:@selector(setAttributedPlaceholder:)]) {
        field.attributedPlaceholder = [[NSAttributedString alloc] initWithString:bar.placeholder ?: @""
                                                                      attributes:@{NSForegroundColorAttributeName: color}];
    }
}

void PCExcludeFromBackup(NSString *path)
{
    NSString * __unsafe_unretained *key = (NSString * __unsafe_unretained *)dlsym(RTLD_DEFAULT, "NSURLIsExcludedFromBackupKey");
    if (key && *key) {
        [[NSURL fileURLWithPath:path] setResourceValue:@YES forKey:*key error:NULL];
    } else {
        unsigned char yes = 1;
        setxattr(path.fileSystemRepresentation, "com.apple.MobileBackup", &yes, 1, 0, 0);
    }
}

UIImage *PCStretchImage(UIImage *image, UIEdgeInsets insets)
{
    if ([image respondsToSelector:@selector(resizableImageWithCapInsets:resizingMode:)]) {
        return [image resizableImageWithCapInsets:insets resizingMode:UIImageResizingModeStretch];
    }
    return [image resizableImageWithCapInsets:insets];
}

void PCShareOrCopyText(NSString *text, UIViewController *presenter)
{
    if (!text.length) return;
    [UIPasteboard generalPasteboard].string = text;
    Class actCls = NSClassFromString(@"UIActivityViewController");
    if (actCls && presenter) {
        id vc = [[actCls alloc] initWithActivityItems:@[ text ] applicationActivities:nil];
        if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad && [vc respondsToSelector:@selector(popoverPresentationController)]) {
            id pop = [vc valueForKey:@"popoverPresentationController"];
            if (pop) {
                [pop setValue:presenter.view forKey:@"sourceView"];
                [pop setValue:[NSValue valueWithCGRect:CGRectMake(presenter.view.bounds.size.width * 0.5, 44, 1, 1)] forKey:@"sourceRect"];
            }
        }
        [presenter presentViewController:vc animated:YES completion:nil];
    } else {
        [RetroUIKit showAlertWithTitle:@"PCAPiOS" message:@"Copied to clipboard."];
    }
}

@implementation PCEarlierUI

+ (void)attachRefreshControlToTableView:(UITableView *)tableView target:(id)target action:(SEL)action
{
    Class cls = NSClassFromString(@"UIRefreshControl");
    if (!cls || !tableView) return;
    UIControl *rc = [[cls alloc] init];
    [rc addTarget:target action:action forControlEvents:UIControlEventValueChanged];
    [tableView addSubview:rc];
}

+ (void)endRefreshing:(id)refreshControl
{
    if (refreshControl && [refreshControl respondsToSelector:@selector(endRefreshing)]) {
        [refreshControl endRefreshing];
    }
}

+ (void)presentShareForText:(NSString *)text
                   fromRect:(CGRect)rect
                     inView:(UIView *)view
             viewController:(UIViewController *)vc
{
    (void)rect;
    (void)view;
    PCShareOrCopyText(text, vc);
}

@end
