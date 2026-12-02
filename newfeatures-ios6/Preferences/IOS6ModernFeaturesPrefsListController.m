#import "IOS6ModernFeaturesPrefsListController.h"
#import "Modules/IOS6ModernFeaturesPrefsModuleCell.h"

static NSString *const kPrefsPath = @"/var/mobile/Library/Preferences/com.local.ios6modernfeatures.plist";

@interface IOS6ModernFeaturesPrefsListController ()
@property (nonatomic, strong) NSArray *moduleIdentifiers;
@property (nonatomic, strong) NSDictionary *moduleDisplayNames;
@end

@implementation IOS6ModernFeaturesPrefsListController

- (id)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"iOS 6 Modern Features", @"Settings bundle title");
    [self loadModuleList];
}

- (void)writeEnabledToPrefs:(BOOL)enabled forIdentifier:(NSString *)identifier {
    NSMutableDictionary *prefs = [NSMutableDictionary dictionaryWithContentsOfFile:kPrefsPath];
    if (!prefs) {
        prefs = [NSMutableDictionary dictionary];
    }
    prefs[[NSString stringWithFormat:@"ModuleEnabled_%@", identifier]] = @(enabled);
    [prefs writeToFile:kPrefsPath atomically:YES];
}

- (void)loadModuleList {
    // Known module identifiers and their display names
    self.moduleIdentifiers = @[@"controlcenter", @"flashlight", @"wifi", @"bluetooth", @"battery", @"keyboard", @"texthandling", @"camera", @"privacy", @"filemanagement", @"callblocking", @"test"];
    self.moduleDisplayNames = @{
        @"controlcenter": NSLocalizedString(@"Control Center", @"Control Center module"),
        @"flashlight": NSLocalizedString(@"Flashlight", @"Flashlight module"),
        @"wifi": NSLocalizedString(@"Wi-Fi", @"Wi-Fi module"),
        @"bluetooth": NSLocalizedString(@"Bluetooth", @"Bluetooth module"),
        @"battery": NSLocalizedString(@"Battery", @"Battery module"),
        @"keyboard": NSLocalizedString(@"Keyboard", @"Keyboard module"),
        @"texthandling": NSLocalizedString(@"Text Handling", @"Text handling module"),
        @"camera": NSLocalizedString(@"Camera", @"Camera module"),
        @"privacy": NSLocalizedString(@"Privacy", @"Privacy module"),
        @"filemanagement": NSLocalizedString(@"File Management", @"File management module"),
        @"callblocking": NSLocalizedString(@"Silence Unknown Callers", @"Silence Unknown Callers module"),
        @"test": NSLocalizedString(@"Test Module", @"Test module"),
    };
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSInteger count = [super tableView:tableView numberOfRowsInSection:section];
    return count + [self.moduleIdentifiers count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSInteger baseCount = [super tableView:tableView numberOfRowsInSection:0];
    
    if (indexPath.row < baseCount) {
        return [super tableView:tableView cellForRowAtIndexPath:indexPath];
    }
    
    // Module cells
    NSString *identifier = self.moduleIdentifiers[indexPath.row - baseCount];
    NSString *displayName = self.moduleDisplayNames[identifier];
    static NSString *CellIdentifier = @"ModuleCell";
    
    IOS6ModernFeaturesPrefsModuleCell *cell = [tableView dequeueReusableCellWithIdentifier:CellIdentifier];
    if (!cell) {
        cell = [[IOS6ModernFeaturesPrefsModuleCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellIdentifier];
    }
    
    [cell configureWithIdentifier:identifier displayName:displayName target:self action:@selector(moduleSwitchChanged:)];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSInteger baseCount = [super tableView:tableView numberOfRowsInSection:0];
    
    if (indexPath.row >= baseCount) {
        // Module selected - could push detail view
    }
    
    [super tableView:tableView didSelectRowAtIndexPath:indexPath];
}

- (void)moduleSwitchChanged:(UISwitch *)sender {
    NSString *identifier = sender.accessibilityIdentifier;
    if (identifier) {
        BOOL enabled = sender.isOn;
        [self writeEnabledToPrefs:enabled forIdentifier:identifier];
        
        // Post notification for tweak to pick up
        [[NSNotificationCenter defaultCenter] postNotificationName:@"IOS6ModernFeaturesModuleChanged" object:nil userInfo:@{@"identifier": identifier, @"enabled": @(enabled)}];
    }
}

@end