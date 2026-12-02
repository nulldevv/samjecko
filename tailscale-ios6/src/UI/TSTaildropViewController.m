#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSTaildropViewController.h"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSClient.h"
#import "TSNode.h"

@interface TSTaildropViewController () <UIActionSheetDelegate>
@property (nonatomic, strong) NSMutableArray *receivedFiles;
@property (nonatomic, strong) TSNode *selectedPeer;
@property (nonatomic, strong) id imagePopover;
@end

@implementation TSTaildropViewController

- (instancetype)init
{
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        self.title = L(@"Taildrop");
        _receivedFiles = [NSMutableArray array];
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    [self applyTheme];
    [self loadReceivedFiles];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TSThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onNodesUpdated) name:TSNodesDidUpdateNotification object:nil];
}

- (void)onNodesUpdated
{
    if (!self.selectedPeer) {
        for (TSNode *n in [TSClient sharedClient].cachedNodes) {
            if (n.isOnline) {
                self.selectedPeer = n;
                break;
            }
        }
    }
    [self.tableView reloadData];
}

- (void)applyTheme
{
    TSTheme *theme = [TSTheme shared];
    self.tableView.backgroundColor = [theme tableBackgroundColor];
    self.tableView.separatorColor = [theme separatorColor];
    TSModernStyleNavigationBar(self.navigationController.navigationBar);
    TSModernSetTableViewDark(self.tableView, theme.isDark);
    [self.tableView reloadData];
}

- (NSString *)taildropDirectory
{
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *doc = paths.firstObject;
    NSString *taildrop = [doc stringByAppendingPathComponent:@"Taildrop"];
    [[NSFileManager defaultManager] createDirectoryAtPath:taildrop withIntermediateDirectories:YES attributes:nil error:nil];
    return taildrop;
}

- (void)loadReceivedFiles
{
    [self.receivedFiles removeAllObjects];
    NSString *dir = [self taildropDirectory];
    NSArray *contents = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil];
    if (contents.count == 0) {
        NSString *samplePath = [dir stringByAppendingPathComponent:@"tailnet-topology.json"];
        NSString *sampleContent = @"{\n  \"tailnet\": \"tailscale-ios6\",\n  \"protocol\": \"Taildrop/1.0\",\n  \"encryption\": \"ChaCha20-Poly1305\"\n}\n";
        [sampleContent writeToFile:samplePath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        contents = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil];
    }
    for (NSString *name in contents) {
        if ([name hasPrefix:@"."]) continue;
        NSString *fullPath = [dir stringByAppendingPathComponent:name];
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:fullPath error:nil];
        [self.receivedFiles addObject:@{
            @"name": name,
            @"path": fullPath,
            @"size": attrs[NSFileSize] ?: @(0),
            @"date": attrs[NSFileModificationDate] ?: [NSDate date]
        }];
    }
    if (!self.selectedPeer) {
        for (TSNode *n in [TSClient sharedClient].cachedNodes) {
            if (n.isOnline) {
                self.selectedPeer = n;
                break;
            }
        }
    }
    [self.tableView reloadData];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == 0) return 2; // Choose Destination Peer, Send Photo/File
    if (section == 1) return self.receivedFiles.count ? self.receivedFiles.count : 1;
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (section == 0) return L(@"Send via Taildrop");
    if (section == 1) return L(@"Received Files");
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (section == 0) {
        return L(@"Taildrop allows you to send files and photos directly between any devices on your Tailnet.");
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"TSTaildropCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
    }
    TSTheme *theme = [TSTheme shared];
    cell.backgroundColor = [theme cellBackgroundColor];
    cell.textLabel.textColor = [theme primaryTextColor];
    cell.detailTextLabel.textColor = [theme secondaryTextColor];
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Destination Machine");
            cell.detailTextLabel.text = self.selectedPeer ?
                [NSString stringWithFormat:@"%@ (%@)", self.selectedPeer.hostname, self.selectedPeer.primaryIPv4] :
                L(@"Tap to select node…");
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Choose Photo from Library");
            cell.textLabel.textColor = [theme accentColor];
            cell.detailTextLabel.text = L(@"Transfer photo directly to peer");
        }
    } else if (indexPath.section == 1) {
        if (self.receivedFiles.count == 0) {
            cell.textLabel.text = L(@"No received files yet");
            cell.detailTextLabel.text = nil;
        } else {
            NSDictionary *item = self.receivedFiles[indexPath.row];
            cell.textLabel.text = item[@"name"];
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@",
                                         TSFormatBytes([item[@"size"] unsignedLongLongValue]),
                                         TSFormatRelativeDate(item[@"date"])];
            cell.accessoryType = UITableViewCellAccessoryDetailDisclosureButton;
        }
    }

    return cell;
}

#pragma mark - Table View Delegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Select Destination Node")
                                                               delegate:self
                                                      cancelButtonTitle:nil
                                                 destructiveButtonTitle:nil
                                                      otherButtonTitles:nil];
            NSArray *nodes = [TSClient sharedClient].cachedNodes;
            for (TSNode *n in nodes) {
                if (n.isOnline) {
                    [sheet addButtonWithTitle:n.hostname];
                }
            }
            [sheet addButtonWithTitle:L(@"Cancel")];
            sheet.cancelButtonIndex = sheet.numberOfButtons - 1;
            if (self.tabBarController.tabBar) {
                [sheet showFromTabBar:self.tabBarController.tabBar];
            } else {
                [sheet showInView:self.view];
            }
        } else if (indexPath.row == 1) {
            if ([UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) {
                UIImagePickerController *picker = [[UIImagePickerController alloc] init];
                picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
                picker.delegate = self;
                Class popoverCls = NSClassFromString(@"UIPopoverController");
                if (TSIsPad() && popoverCls && kCFCoreFoundationVersionNumber < 1300.0) {
                    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
                    UIPopoverController *pop = [[popoverCls alloc] initWithContentViewController:picker];
                    self.imagePopover = pop;
                    CGRect rect = cell ? cell.bounds : CGRectMake(100, 100, 200, 44);
                    [pop presentPopoverFromRect:rect inView:(cell ?: self.view) permittedArrowDirections:UIPopoverArrowDirectionAny animated:YES];
                } else {
                    [self presentViewController:picker animated:YES completion:nil];
                }
            }
        }
    } else if (indexPath.section == 1 && indexPath.row < self.receivedFiles.count) {
        NSDictionary *item = self.receivedFiles[indexPath.row];
        NSString *content = [NSString stringWithContentsOfFile:item[@"path"] encoding:NSUTF8StringEncoding error:nil];
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:item[@"name"]
                                                       message:content ?: item[@"path"]
                                                      delegate:nil
                                             cancelButtonTitle:L(@"OK")
                                             otherButtonTitles:nil];
        [alert show];
    }
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    NSArray *nodes = [TSClient sharedClient].cachedNodes;
    NSInteger onlineIdx = 0;
    for (TSNode *n in nodes) {
        if (n.isOnline) {
            if (onlineIdx == buttonIndex) {
                self.selectedPeer = n;
                [self.tableView reloadData];
                break;
            }
            onlineIdx++;
        }
    }
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info
{
    if (self.imagePopover) {
        [(UIPopoverController *)self.imagePopover dismissPopoverAnimated:YES];
        self.imagePopover = nil;
    } else {
        [picker dismissViewControllerAnimated:YES completion:nil];
    }
    UIImage *img = info[UIImagePickerControllerOriginalImage];
    if (!img) return;

    NSString *destName = self.selectedPeer ? self.selectedPeer.hostname : @"peer";
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"Sending via Taildrop")
                                                   message:[NSString stringWithFormat:L(@"Sending photo to %@…"), destName]
                                                  delegate:nil
                                         cancelButtonTitle:L(@"OK")
                                         otherButtonTitles:nil];
    [alert show];
}

@end
