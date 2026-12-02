#import "S6DownloadsViewController.h"
#import "S6DownloadManager.h"
#import "S6OfflineStore.h"
#import "S6Models.h"
#import "S6Player.h"
#import "S6Settings.h"
#import "S6Router.h"
#import "S6TrackListViewController.h"
#import "S6Theme.h"
#import "S6Cells.h"
#import "S6Modern.h"
#import "S6Utils.h"
#import "S6Common.h"
@interface S6DownloadSearchBar : UISearchBar
@end
@implementation S6DownloadSearchBar
- (void)layoutSubviews {
    [super layoutSubviews];
    UITextField *field=S6ModernSearchBarTextField(self);
    field.textColor=[[S6Theme shared] primaryTextColor];
    S6StylePlaceholder(self,[[S6Theme shared] secondaryTextColor]);
    NSMutableArray *nodes=[NSMutableArray arrayWithArray:self.subviews];
    for(NSUInteger i=0;i<nodes.count;i++) {
        UIView *node=nodes[i];[nodes addObjectsFromArray:node.subviews];
        if([node isKindOfClass:[UILabel class]]){((UILabel *)node).textColor=[[S6Theme shared] secondaryTextColor];node.alpha=1;}
    }
}
@end
@interface S6DownloadsViewController ()
@property (nonatomic,strong) NSArray *tracks;
@property (nonatomic,strong) NSArray *jobs;
@property (nonatomic,strong) NSArray *collections;
@property (nonatomic,copy) NSString *query;
@end
@implementation S6DownloadsViewController
- (instancetype)init { if((self=[super initWithStyle:UITableViewStylePlain]))self.title=L(@"Downloads");return self; }
- (void)viewDidLoad {
    [super viewDidLoad];[[S6Theme shared] applyToTableView:self.tableView];
    UISearchBar *search=[[S6DownloadSearchBar alloc] initWithFrame:CGRectMake(0,0,320,44)];search.delegate=self;[[S6Theme shared] applyToSearchBar:search];search.placeholder=L(@"Search downloads");search.tintColor=[UIColor darkGrayColor];self.tableView.tableHeaderView=search;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:L(@"Manage") style:UIBarButtonItemStyleBordered target:self action:@selector(manage)];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:S6DownloadsDidChangeNotification object:nil];[self reload];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)reload { self.tracks=[S6OfflineStore search:self.query];self.jobs=[S6DownloadManager shared].jobs;NSMutableArray *collections=[NSMutableArray array];for(NSDictionary *c in [S6OfflineStore collections])if(!self.query.length || [c[@"title"] rangeOfString:self.query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location!=NSNotFound)[collections addObject:c];self.collections=collections;
    self.navigationItem.prompt=nil;self.title=[S6Settings offlineMode]?[NSString stringWithFormat:@"%@ · %@",L(@"Downloads"),L(@"Offline")]:L(@"Downloads");[self.tableView reloadData]; }
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText { self.query=searchText;[self reload]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar { [searchBar resignFirstResponder]; }
- (void)manage {
    S6DownloadManager *m=[S6DownloadManager shared];S6ActionSheet *s=[[S6ActionSheet alloc] initWithTitle:L(@"Downloads")];
    [s addButton:m.paused?L(@"Resume downloads"):L(@"Pause downloads") action:^{m.paused=!m.paused;}];
    [s addButton:[S6Settings offlineMode]?L(@"Go online"):L(@"Use offline") action:^{[S6Settings setOfflineMode:![S6Settings offlineMode]];[self reload];}];
    [s addButton:L(@"Retry failed downloads") action:^{[m retryFailed];}];
    [s addButton:L(@"Download quality") action:^{
        S6ActionSheet *q=[[S6ActionSheet alloc] initWithTitle:L(@"Download quality")];NSArray *titles=@[L(@"Normal"),L(@"High"),L(@"Very high")];
        for(NSUInteger i=0;i<3;i++){S6Quality quality=(S6Quality)i;[q addButton:titles[i] action:^{[S6Settings setDownloadQuality:quality];
            S6ActionSheet *update=[[S6ActionSheet alloc] initWithTitle:L(@"Apply to existing downloads?")];
            [update addButton:L(@"Keep existing") action:^{}];
            [update addButton:L(@"Download again") action:^{NSArray *old=[S6OfflineStore search:nil];for(S6Track *t in old)[m removeURI:t.uri];[m enqueueTracks:old context:@"sixify:downloads" title:L(@"Downloaded songs")];}];
            [update showFromView:self.view inController:self];
        }];}[q showFromView:self.view inController:self];
    }];
    [s addDestructiveButton:L(@"Cancel pending downloads") action:^{[m cancelAll];}];
    [s showFromView:self.view inController:self];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s==0?self.jobs.count:s==1?self.collections.count:MAX((NSUInteger)1,self.tracks.count); }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s==0?(self.jobs.count?([S6DownloadManager shared].paused?L(@"Downloads paused"):L(@"Download queue")):nil):s==1?(self.collections.count?L(@"Albums and playlists"):nil):L(@"Downloaded songs"); }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];[[S6Theme shared] styleCell:c];
    if(p.section==0){NSDictionary *j=self.jobs[p.row];S6Track *track=[S6Track trackFromJSON:j[@"track"]];c.textLabel.text=track.name;
        c.detailTextLabel.text=[j[@"state"] isEqual:@"failed"]?j[@"error"]:[j[@"state"] isEqual:@"downloading"]?[NSString stringWithFormat:@"%ld%%",(long)([j[@"progress"] floatValue]*100)]:L(@"Waiting");
    }else if(p.section==1){NSDictionary *a=self.collections[p.row];c.textLabel.text=a[@"title"];UIButton *more=[[S6Theme shared] outlineButtonWithTitle:L(@"More")];more.frame=CGRectMake(0,0,64,30);more.tag=p.row;[more addTarget:self action:@selector(collectionActions:) forControlEvents:UIControlEventTouchUpInside];c.accessoryView=more;}
    else if(self.tracks.count){S6Track *track=self.tracks[p.row];c.textLabel.text=track.name;c.detailTextLabel.text=[track artistNames];}
    else {c.textLabel.text=L(@"No downloads yet");c.detailTextLabel.text=L(@"Download music from a song, album or playlist menu.");c.detailTextLabel.numberOfLines=0;c.selectionStyle=UITableViewCellSelectionStyleNone;}
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if(p.section==2 && self.tracks.count)[[S6Player shared] playTracks:self.tracks startingAt:p.row contextURI:@"sixify:downloads" contextName:L(@"Downloads")];
    else if(p.section==1){NSDictionary *a=self.collections[p.row];NSMutableArray *tracks=[NSMutableArray array];for(NSString *uri in a[@"tracks"]){NSDictionary *e=[S6OfflineStore downloadForURI:uri];S6Track *track=e?[S6Track trackFromJSON:e[@"track"]]:nil;if(track)[tracks addObject:track];}[self.navigationController pushViewController:[[S6TrackListViewController alloc] initWithTracks:tracks title:a[@"title"] contextURI:a[@"uri"]] animated:YES];}
    else if(p.section==0){NSDictionary *j=self.jobs[p.row];S6ActionSheet *s=[[S6ActionSheet alloc] initWithTitle:L(@"Downloads")];[s addButton:L(@"Retry failed downloads") action:^{[[S6DownloadManager shared] retryFailed];}];[s addDestructiveButton:L(@"Remove download") action:^{[[S6DownloadManager shared] removeURI:j[@"uri"]];}];[s showFromView:[t cellForRowAtIndexPath:p] inController:self];}
}
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)section {NSString *title=[self tableView:t titleForHeaderInSection:section];return title?S6SectionHeader(title,t.bounds.size.width):nil;}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)section {return [self tableView:t titleForHeaderInSection:section]?26:0;}
- (void)collectionActions:(UIButton *)sender {[self tableView:self.tableView accessoryButtonTappedForRowWithIndexPath:[NSIndexPath indexPathForRow:sender.tag inSection:1]];}
- (void)tableView:(UITableView *)tableView accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)p {
    if(p.section!=1)return;NSDictionary *collection=self.collections[p.row];S6ActionSheet *sheet=[[S6ActionSheet alloc] initWithTitle:collection[@"title"]];
    [sheet addButton:L(@"Refresh downloaded playlist") action:^{[[S6DownloadManager shared] refreshCollection:collection];}];
    [sheet addDestructiveButton:L(@"Remove downloaded collection") action:^{
        NSArray *others=[S6OfflineStore collections];NSMutableSet *keep=[NSMutableSet set];
        for(NSDictionary *other in others)if(![other[@"uri"] isEqual:collection[@"uri"]])[keep addObjectsFromArray:other[@"tracks"]];
        for(NSString *uri in collection[@"tracks"])if(![keep containsObject:uri])[[S6DownloadManager shared] removeURI:uri];
        [S6OfflineStore removeCollection:collection[@"uri"]];
    }];[sheet showFromView:[tableView cellForRowAtIndexPath:p] inController:self];
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)p { return p.section==0 || (p.section==2 && self.tracks.count); }
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)p { if(style==UITableViewCellEditingStyleDelete){NSString *uri=p.section==0?[self.jobs[p.row] objectForKey:@"uri"]:((S6Track *)self.tracks[p.row]).uri;[[S6DownloadManager shared] removeURI:uri];} }
@end
