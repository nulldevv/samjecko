#import "S6ListViewController.h"
#import "S6Common.h"
NSDictionary *S6EarlierUICompatibilityTest(void) {
    S6ListViewController *list=[[S6ListViewController alloc] initWithStyle:UITableViewStylePlain];
    (void)list.view;[list setValue:nil forKey:@"pullControl"];
    UIBarButtonItem *more=[[UIBarButtonItem alloc] initWithTitle:@"More" style:UIBarButtonItemStyleBordered target:nil action:NULL];list.navigationItem.rightBarButtonItem=more;
    [list updateRefreshButton];BOOL preserved=[list.navigationItem.rightBarButtonItems containsObject:more] && list.navigationItem.rightBarButtonItems.count==2;
    [list updateRefreshButton];BOOL unique=list.navigationItem.rightBarButtonItems.count==2;
    return @{@"existingMenuPreserved":@(preserved),@"noDuplicateRefresh":@(unique),@"backButtonPreserved":@(list.navigationItem.leftBarButtonItem==nil)};
}
