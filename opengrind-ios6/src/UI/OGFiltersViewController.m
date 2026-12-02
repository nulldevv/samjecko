#import "OGFiltersViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"

@interface OGFiltersViewController ()
@property (nonatomic, strong) OGGridFilters *draft;
@end

@implementation OGFiltersViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Filters");
    self.draft = self.filters ? [self.filters copy] : [[OGGridFilters alloc] init];
    [OGTheme styleTableView:self.tableView];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Reset")
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(onReset)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Apply")
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(onApplyFilters)];
}

- (void)onReset
{
    [self.draft reset];
    [self.tableView reloadData];
}

- (void)onApplyFilters
{
    if (self.onApply) self.onApply(self.draft);
    [self.navigationController dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Table Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 6; // Toggles, Age Range, Positions, Body Types, Looking For, Tribes
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    switch (section) {
        case 0: return 5;
        case 1: return 2;
        case 2: return [OGProfile allPositionIDs].count;
        case 3: return [OGProfile allBodyTypeIDs].count;
        case 4: return [OGProfile allLookingForIDs].count;
        case 5: return [OGProfile allTribeIDs].count;
        default: return 0;
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section
{
    return 28.0f;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section
{
    NSArray *titles = @[L(@"Quick Toggles"), L(@"Age Range"), L(@"Position"), L(@"Body Type"), L(@"Looking For"), L(@"Tribes")];
    return [OGTheme styledSectionHeaderWithTitle:[titles objectAtIndex:section] width:tableView.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"FilterCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cid];
    }
    cell.backgroundColor = [OGTheme cardBg];
    cell.textLabel.textColor = [OGTheme textPrimary];
    cell.textLabel.font = [UIFont systemFontOfSize:15.0f];
    cell.detailTextLabel.textColor = [OGTheme gold];
    cell.detailTextLabel.font = [UIFont boldSystemFontOfSize:14.0f];
    cell.detailTextLabel.text = nil;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleGray;

    if (indexPath.section == 0) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        NSArray *labels = @[L(@"Online Only"), L(@"Fresh Profiles"), L(@"Photo Only"), L(@"Face Photo Only"), L(@"Favorites Only")];
        cell.textLabel.text = [labels objectAtIndex:indexPath.row];
        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
        if ([sw respondsToSelector:@selector(setOnTintColor:)]) {
            sw.onTintColor = [OGTheme gold];
        }
        sw.tag = indexPath.row;
        BOOL on = NO;
        switch (indexPath.row) {
            case 0: on = self.draft.onlineOnly; break;
            case 1: on = self.draft.freshOnly; break;
            case 2: on = self.draft.photoOnly; break;
            case 3: on = self.draft.faceOnly; break;
            case 4: on = self.draft.favoritesOnly; break;
        }
        sw.on = on;
        [sw addTarget:self action:@selector(onSwitchChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }

    if (indexPath.section == 1) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        BOOL isMin = (indexPath.row == 0);
        NSInteger val = isMin ? self.draft.ageMin : self.draft.ageMax;
        cell.textLabel.text = isMin ? L(@"Minimum Age") : L(@"Maximum Age");
        cell.detailTextLabel.text = val > 0 ? [NSString stringWithFormat:@"%ld", (long)val] : L(@"Any");

        UIView *ctrlWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 150, 32)];
        UILabel *valLbl = [[UILabel alloc] initWithFrame:CGRectMake(0, 4, 48, 24)];
        valLbl.backgroundColor = [UIColor clearColor];
        valLbl.textColor = [OGTheme gold];
        valLbl.font = [UIFont boldSystemFontOfSize:14.0f];
        [OGTheme setAlignment:UITextAlignmentRight onLabel:valLbl];
        valLbl.text = val > 0 ? [NSString stringWithFormat:@"%ld", (long)val] : L(@"Any");
        [ctrlWrap addSubview:valLbl];

        UIStepper *step = [[UIStepper alloc] initWithFrame:CGRectMake(54, 2, 94, 29)];
        step.minimumValue = 17; // 17 == Any (0)
        step.maximumValue = 80;
        step.stepValue = 1;
        step.value = val > 0 ? val : 17;
        step.tag = indexPath.row;
        [step addTarget:self action:@selector(onAgeStepperChanged:) forControlEvents:UIControlEventValueChanged];
        [ctrlWrap addSubview:step];
        cell.accessoryView = ctrlWrap;
        cell.detailTextLabel.text = nil;
        return cell;
    }

    NSNumber *itemId = nil;
    NSString *title = nil;
    NSMutableArray *selectedArr = nil;

    if (indexPath.section == 2) {
        itemId = [[OGProfile allPositionIDs] objectAtIndex:indexPath.row];
        title = [OGProfile positionName:[itemId integerValue]];
        selectedArr = self.draft.positions;
    } else if (indexPath.section == 3) {
        itemId = [[OGProfile allBodyTypeIDs] objectAtIndex:indexPath.row];
        title = [OGProfile bodyTypeName:[itemId integerValue]];
        selectedArr = self.draft.bodyTypes;
    } else if (indexPath.section == 4) {
        itemId = [[OGProfile allLookingForIDs] objectAtIndex:indexPath.row];
        title = [OGProfile lookingForName:[itemId integerValue]];
        selectedArr = self.draft.lookingFor;
    } else if (indexPath.section == 5) {
        itemId = [[OGProfile allTribeIDs] objectAtIndex:indexPath.row];
        title = [OGProfile tribeName:[itemId integerValue]];
        selectedArr = self.draft.tribes;
    }

    cell.textLabel.text = title;
    BOOL checked = itemId && [selectedArr containsObject:itemId];
    cell.accessoryType = checked ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    if (checked) cell.textLabel.textColor = [OGTheme goldLight];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section < 2) return;

    NSNumber *itemId = nil;
    NSMutableArray *arr = nil;
    if (indexPath.section == 2) { itemId = [[OGProfile allPositionIDs] objectAtIndex:indexPath.row]; arr = self.draft.positions; }
    else if (indexPath.section == 3) { itemId = [[OGProfile allBodyTypeIDs] objectAtIndex:indexPath.row]; arr = self.draft.bodyTypes; }
    else if (indexPath.section == 4) { itemId = [[OGProfile allLookingForIDs] objectAtIndex:indexPath.row]; arr = self.draft.lookingFor; }
    else if (indexPath.section == 5) { itemId = [[OGProfile allTribeIDs] objectAtIndex:indexPath.row]; arr = self.draft.tribes; }

    if (!itemId || !arr) return;
    if ([arr containsObject:itemId]) [arr removeObject:itemId];
    else [arr addObject:itemId];

    [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
}

- (void)onSwitchChanged:(UISwitch *)sw
{
    switch (sw.tag) {
        case 0: self.draft.onlineOnly = sw.on; break;
        case 1: self.draft.freshOnly = sw.on; break;
        case 2: self.draft.photoOnly = sw.on; break;
        case 3: self.draft.faceOnly = sw.on; break;
        case 4: self.draft.favoritesOnly = sw.on; break;
    }
}

- (void)onAgeStepperChanged:(UIStepper *)step
{
    NSInteger v = (NSInteger)step.value;
    if (v <= 17) v = 0;
    if (step.tag == 0) {
        self.draft.ageMin = v;
    } else {
        self.draft.ageMax = v;
    }
    [self.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:step.tag inSection:1]] withRowAnimation:UITableViewRowAnimationNone];
}

@end
