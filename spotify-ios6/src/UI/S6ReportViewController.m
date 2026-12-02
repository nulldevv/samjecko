#import "S6ReportViewController.h"
#import "S6Settings.h"
#import "S6Session.h"
#import "S6OfflineStore.h"
#import "S6DownloadManager.h"
#import "S6Player.h"
#import "S6Theme.h"
#import "S6Utils.h"
#import "S6Common.h"
#import <MessageUI/MessageUI.h>
@interface S6ReportViewController () <MFMailComposeViewControllerDelegate>
@property(nonatomic,strong) UITextView *text;
@end
@implementation S6ReportViewController
- (void)viewDidLoad {
    [super viewDidLoad];self.title=L(@"Report a problem");self.view.backgroundColor=[[S6Theme shared] backgroundColor];
    self.text=[[UITextView alloc] initWithFrame:self.view.bounds];self.text.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.text.font=[[S6Theme shared] bodyFont];self.text.textColor=[[S6Theme shared] primaryTextColor];self.text.backgroundColor=[UIColor clearColor];
    // Allowlist fields: no raw logs, account names, track names, cookies, tokens or signed URLs.
    NSDictionary *u=[S6OfflineStore storageUsage];NSUInteger failed=0;for(NSDictionary *j in [S6DownloadManager shared].jobs)if([j[@"state"] isEqual:@"failed"])failed++;
    self.text.text=[NSString stringWithFormat:@"%@\n\n\nSixify %@\niOS %@ (%@)\nSession state: %ld\nPlayback: %@; loading: %@; format: %@\nDownloads: %lu; queued: %lu; failed: %lu\nStorage: audio %@, pages %@, other %@\nStreaming quality: %ld; download quality: %ld\n",L(@"Describe the problem and how to reproduce it:"),[S6Utils appVersion],[UIDevice currentDevice].systemVersion,[S6Utils deviceModel],(long)[S6Session shared].state,[S6Player shared].playing?@"yes":@"no",[S6Player shared].loading?@"yes":@"no",[S6Player shared].formatName ?: @"-",(unsigned long)[S6OfflineStore downloads].count,(unsigned long)[S6DownloadManager shared].jobs.count,(unsigned long)failed,u[@"audio"],u[@"pages"],u[@"other"],(long)[S6Settings quality],(long)[S6Settings downloadQuality]];
    [self.view addSubview:self.text];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:L(@"Send") style:UIBarButtonItemStyleBordered target:self action:@selector(send)];
    self.toolbarItems=@[[[UIBarButtonItem alloc] initWithTitle:L(@"Copy report") style:UIBarButtonItemStyleBordered target:self action:@selector(copyReport)]];
}
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated];[self.navigationController setToolbarHidden:NO animated:animated]; }
- (void)viewWillDisappear:(BOOL)animated { [super viewWillDisappear:animated];[self.navigationController setToolbarHidden:YES animated:animated]; }
- (void)copyReport { [UIPasteboard generalPasteboard].string=self.text.text; }
- (void)send {
    if(![MFMailComposeViewController canSendMail]){[self copyReport];[S6Utils alertWithTitle:L(@"Report copied") message:L(@"The report has been copied to the clipboard.")];return;}
    MFMailComposeViewController *mail=[MFMailComposeViewController new];mail.mailComposeDelegate=self;[mail setToRecipients:@[]];[mail setSubject:[@"Sixify problem report " stringByAppendingString:[S6Utils appVersion]]];[mail setMessageBody:self.text.text isHTML:NO];[self presentViewController:mail animated:YES completion:nil];
}
- (void)mailComposeController:(MFMailComposeViewController *)controller didFinishWithResult:(MFMailComposeResult)result error:(NSError *)error { [self dismissViewControllerAnimated:YES completion:nil]; }
@end
