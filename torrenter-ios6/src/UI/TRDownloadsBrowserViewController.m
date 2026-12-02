#import "TRDownloadsBrowserViewController.h"
#import "TRTheme.h"
#import "TRCommon.h"
#import "TRSettings.h"
#import <MediaPlayer/MediaPlayer.h>

@interface TRDownloadsBrowserViewController () <UIDocumentInteractionControllerDelegate> {
    NSArray *_files;
    UIDocumentInteractionController *_docController;
}
@end

@implementation TRDownloadsBrowserViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Downloads");
    self.tableView.rowHeight = 56.0;

    UIBarButtonItem *refreshBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reloadFiles)];
    self.navigationItem.rightBarButtonItem = refreshBtn;

    [self applyTheme];
    [self reloadFiles];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TRThemeDidChangeNotification object:nil];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self reloadFiles];
}

- (void)applyTheme
{
    TRTheme *th = [TRTheme shared];
    self.view.backgroundColor = [th tableBackgroundColor];
    self.tableView.backgroundColor = [th tableBackgroundColor];
    self.tableView.separatorColor = [th separatorColor];
    [self.tableView reloadData];
}

- (void)reloadFiles
{
    NSString *dir = [TRSettings sharedSettings].downloadPath;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *items = [fm contentsOfDirectoryAtPath:dir error:nil];
    NSMutableArray *res = [NSMutableArray array];

    for (NSString *name in items) {
        if ([name hasPrefix:@"."] || [name isEqualToString:@"torrents.plist"]) continue;
        NSString *fullPath = [dir stringByAppendingPathComponent:name];
        NSDictionary *attrs = [fm attributesOfItemAtPath:fullPath error:nil];
        unsigned long long sz = [attrs fileSize];
        BOOL isDir = NO;
        [fm fileExistsAtPath:fullPath isDirectory:&isDir];
        [res addObject:@{ @"name": name, @"path": fullPath, @"size": @(sz), @"isDir": @(isDir) }];
    }

    _files = [res copy];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return _files.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellId = @"TRDownloadItemCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellId];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }

    NSDictionary *info = _files[indexPath.row];
    cell.textLabel.text = info[@"name"];
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14];
    cell.textLabel.textColor = [[TRTheme shared] primaryTextColor];
    cell.backgroundColor = [[TRTheme shared] cellBackgroundColor];

    BOOL isDir = [info[@"isDir"] boolValue];
    if (isDir) {
        cell.detailTextLabel.text = L(@"Folder");
    } else {
        cell.detailTextLabel.text = TRFormatBytes([info[@"size"] unsignedLongLongValue]);
    }
    cell.detailTextLabel.textColor = [[TRTheme shared] secondaryTextColor];

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *info = _files[indexPath.row];
    NSString *path = info[@"path"];
    NSString *ext = [[path pathExtension] lowercaseString];

    if ([ext isEqualToString:@"mp4"] || [ext isEqualToString:@"m4v"] || [ext isEqualToString:@"mov"] || [ext isEqualToString:@"mp3"]) {
        // Native Media Player
        NSURL *fileURL = [NSURL fileURLWithPath:path];
        MPMoviePlayerViewController *playerVC = [[MPMoviePlayerViewController alloc] initWithContentURL:fileURL];
        [self presentMoviePlayerViewControllerAnimated:playerVC];
    } else {
        // Open In... controller
        NSURL *fileURL = [NSURL fileURLWithPath:path];
        _docController = [UIDocumentInteractionController interactionControllerWithURL:fileURL];
        _docController.delegate = self;
        UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
        [_docController presentOptionsMenuFromRect:cell.bounds inView:cell animated:YES];
    }
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        NSDictionary *info = _files[indexPath.row];
        NSString *path = info[@"path"];
        [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
        [self reloadFiles];
    }
}

@end
