#import "RVPublisher.h"
#import "RVAuth.h"
#import "RVSocial.h"
#import "RVDivine.h"
#import "RVHTTPRequest.h"
#import "RVWebSocket.h"
#import "RVCommon.h"
#import <AVFoundation/AVFoundation.h>

#import <CommonCrypto/CommonDigest.h>
#include <math.h>

static NSString *PT(NSString *en,NSString *cs) { return [[NSLocale preferredLanguages][0] hasPrefix:@"cs"] ? cs : en; }
static NSDictionary *Upload(NSData *data,NSString *mime,NSError **error)
{
    if (!data.length || data.length > 32*1024*1024) { if(error)*error=RVMakeError(413,PT(@"File is too large.",@"Soubor je příliš velký.")); return nil; }
    unsigned char hash[32]; CC_SHA256(data.bytes,(CC_LONG)data.length,hash);
    NSMutableString *hex=[NSMutableString string]; for(int i=0;i<32;i++)[hex appendFormat:@"%02x",hash[i]];
    NSArray *tags=@[@[@"t",@"upload"],@[@"x",hex],@[@"expiration",[NSString stringWithFormat:@"%lld",(long long)[[NSDate date] timeIntervalSince1970]+300]]];
    NSDictionary *auth=[RVAuth signEventKind:24242 content:@"Upload from Revine" tags:tags error:error];
    if(!auth)return nil;
    NSData *json=[NSJSONSerialization dataWithJSONObject:auth options:0 error:error];
    RVHTTPRequest *request=[[RVHTTPRequest alloc] initWithMethod:@"PUT" URL:[NSURL URLWithString:@"https://blossom.divine.video/upload"]];
    request.headers=@{@"Content-Type":mime,@"Accept":@"application/json",@"Authorization":[@"Nostr " stringByAppendingString:[RVBase64 encode:json]]};
    request.body=data; request.verifyTLS=YES; request.retryOnStaleConnection=NO; request.readTimeout=120;
    __block NSError *failure=nil; request.onComplete=^(NSError *e){failure=e;}; [request runSynchronously]; request.onComplete=nil;
    NSDictionary *result=request.responseBody.length ? RVDict([NSJSONSerialization JSONObjectWithData:request.responseBody options:0 error:NULL]) : nil;
    NSURL *url=[NSURL URLWithString:RVStr(result[@"url"]) ?: @""];
    BOOL host=[@[@"blossom.divine.video",@"media.divine.video",@"cdn.divine.video"] containsObject:[url.host lowercaseString]];
    if(failure || request.statusCode<200 || request.statusCode>=300 || ![RVStr(result[@"sha256"]) isEqual:hex] || !host || ![url.scheme isEqual:@"https"]) {
        if(error)*error=failure ?: RVMakeError(503,PT(@"diVine did not confirm the upload.",@"diVine nepotvrdilo nahrání souboru.")); return nil;
    }
    return result;
}

@interface RVPublishController : UIViewController <UIImagePickerControllerDelegate,UINavigationControllerDelegate,UIActionSheetDelegate>
@property(nonatomic,strong) UITextField *caption;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) NSURL *video;
@property(nonatomic,strong) UIButton *choose;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL choosingPhoto;
@end
@implementation RVPublishController
- (void)viewDidLoad {
    [super viewDidLoad]; self.title=PT(@"Publish to diVine",@"Publikovat na diVine"); self.view.backgroundColor=[UIColor groupTableViewBackgroundColor];
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:PT(@"Cancel",@"Zrušit") style:UIBarButtonItemStylePlain target:self action:@selector(close)];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:PT(@"Publish",@"Publikovat") style:UIBarButtonItemStyleDone target:self action:@selector(publish)];
    self.caption=[[UITextField alloc] initWithFrame:CGRectMake(16,30,288,40)]; self.caption.borderStyle=UITextBorderStyleRoundedRect;
    self.caption.placeholder=PT(@"Caption",@"Popisek"); [self.view addSubview:self.caption];
    self.choose=[UIButton buttonWithType:UIButtonTypeRoundedRect]; self.choose.frame=CGRectMake(16,90,288,44);
    [self.choose setTitle:PT(@"Record / choose video",@"Natočit / vybrat video") forState:UIControlStateNormal];
    [self.choose addTarget:self action:@selector(selectVideo) forControlEvents:UIControlEventTouchUpInside]; [self.view addSubview:self.choose];
    self.status=[[UILabel alloc] initWithFrame:CGRectMake(16,155,288,150)]; self.status.numberOfLines=0; self.status.backgroundColor=[UIColor clearColor];
    self.status.text=PT(@"Publish shares your video publicly on diVine. Videos are limited to six seconds; longer selections are trimmed. Existing read-only sessions require signing out and back in.",@"Publikovat zveřejní video na diVine. Limit je šest sekund; delší výběr se zkrátí. Staré přihlášení pouze pro čtení vyžaduje odhlášení a nové přihlášení.");
    [self.view addSubview:self.status];
    UIButton *photo=[UIButton buttonWithType:UIButtonTypeRoundedRect]; photo.frame=CGRectMake(16,315,288,44);
    [photo setTitle:PT(@"Change profile photo",@"Změnit profilovou fotku") forState:UIControlStateNormal];
    [photo addTarget:self action:@selector(profilePhoto) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:photo];
}
- (void)profilePhoto {
    if(self.busy)return;self.choosingPhoto=YES;
    UIImagePickerController *picker=[UIImagePickerController new];picker.sourceType=UIImagePickerControllerSourceTypePhotoLibrary;
    picker.mediaTypes=@[@"public.image"];picker.delegate=self;picker.allowsEditing=YES;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)close { if(!self.busy){ if(self.video)[[NSFileManager defaultManager] removeItemAtURL:self.video error:NULL]; [self dismissViewControllerAnimated:YES completion:nil]; } }
- (void)selectVideo { if(self.busy)return;self.choosingPhoto=NO; [[[UIActionSheet alloc] initWithTitle:nil delegate:self cancelButtonTitle:PT(@"Cancel",@"Zrušit") destructiveButtonTitle:nil otherButtonTitles:PT(@"Camera",@"Fotoaparát"),PT(@"Video library",@"Knihovna videí"),nil] showInView:self.view]; }
- (void)actionSheet:(UIActionSheet *)sheet clickedButtonAtIndex:(NSInteger)index {
    if(index<0 || index>1)return;
    UIImagePickerControllerSourceType source=index==0 ? UIImagePickerControllerSourceTypeCamera : UIImagePickerControllerSourceTypePhotoLibrary;
    if(![UIImagePickerController isSourceTypeAvailable:source])return;
    UIImagePickerController *picker=[UIImagePickerController new]; picker.sourceType=source; picker.mediaTypes=@[@"public.movie"];
    picker.videoMaximumDuration=6; picker.videoQuality=UIImagePickerControllerQualityTypeMedium; picker.allowsEditing=YES; picker.delegate=self;
    picker.modalPresentationStyle=UIModalPresentationFullScreen; [self presentViewController:picker animated:YES completion:nil];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker { [picker dismissViewControllerAnimated:YES completion:nil]; }
- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info {
    if(self.choosingPhoto){
        UIImage *image=info[UIImagePickerControllerEditedImage] ?: info[UIImagePickerControllerOriginalImage];
        [picker dismissViewControllerAnimated:YES completion:nil];if(!image)return;
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(512,512),YES,1);[image drawInRect:CGRectMake(0,0,512,512)];
        NSData *jpeg=UIImageJPEGRepresentation(UIGraphicsGetImageFromCurrentImageContext(),0.85);UIGraphicsEndImageContext();
        self.busy=YES;self.status.text=PT(@"Updating profile photo…",@"Aktualizuji profilovou fotku…");
        dispatch_async(dispatch_get_global_queue(0,0),^{NSError *error=nil;NSDictionary *blob=Upload(jpeg,@"image/jpeg",&error);
            BOOL ok=blob && [RVSocial updateProfile:@{@"picture":blob[@"url"]} error:&error];
            dispatch_async(dispatch_get_main_queue(),^{self.busy=NO;self.status.text=ok ? PT(@"Profile photo confirmed. The feed may take a moment to refresh.",@"Profilová fotka potvrzena. Aktualizace feedu může chvíli trvat.") : error.localizedDescription ?: PT(@"Not confirmed.",@"Nepotvrzeno.");});
        });return;
    }
    NSURL *url=info[UIImagePickerControllerMediaURL]; [picker dismissViewControllerAnimated:YES completion:nil]; if(!url)return;
    self.busy=YES; self.choose.enabled=NO; self.status.text=PT(@"Preparing video…",@"Připravuji video…");
    AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:nil];
    AVAssetExportSession *exporter=[[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetMediumQuality];
    NSURL *output=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[[[NSUUID UUID] UUIDString] stringByAppendingString:@".mp4"]]];
    exporter.outputURL=output; exporter.outputFileType=AVFileTypeMPEG4; exporter.shouldOptimizeForNetworkUse=YES;
    double seconds=CMTimeGetSeconds(asset.duration);
    if(!isfinite(seconds)||seconds<=0){self.busy=NO;self.choose.enabled=YES;self.status.text=PT(@"Invalid video.",@"Neplatné video.");return;}
    exporter.timeRange=CMTimeRangeMake(kCMTimeZero,CMTimeMakeWithSeconds(MIN(6.0,seconds),600));
    [exporter exportAsynchronouslyWithCompletionHandler:^{ dispatch_async(dispatch_get_main_queue(),^{
        self.busy=NO; self.choose.enabled=YES;
        if(exporter.status==AVAssetExportSessionStatusCompleted){ if(self.video)[[NSFileManager defaultManager] removeItemAtURL:self.video error:NULL]; self.video=output;self.status.text=PT(@"Video ready. Add a caption and tap Publish.",@"Video je připravené. Přidej popisek a klepni na Publikovat."); }
        else {[[NSFileManager defaultManager] removeItemAtURL:output error:NULL];self.status.text=PT(@"Video conversion failed.",@"Převod videa selhal.");}
    }); }];
}
- (void)publish {
    if(self.busy||!self.video)return; self.busy=YES; self.choose.enabled=NO; self.navigationItem.rightBarButtonItem.enabled=NO;
    NSString *caption=self.caption.text ?: @""; self.status.text=PT(@"Uploading and waiting for confirmation…",@"Nahrávám a čekám na potvrzení…");
    NSURL *file=self.video;
    dispatch_async(dispatch_get_global_queue(0,0),^{
        NSError *error=nil; NSData *data=[NSData dataWithContentsOfURL:file options:NSDataReadingMappedIfSafe error:&error];
        NSDictionary *blob=data ? Upload(data,@"video/mp4",&error) : nil;
        NSDictionary *event=nil;
        if(blob){
            AVURLAsset *asset=[AVURLAsset URLAssetWithURL:file options:nil];
            AVAssetImageGenerator *generator=[[AVAssetImageGenerator alloc] initWithAsset:asset];
            generator.appliesPreferredTrackTransform=YES;generator.maximumSize=CGSizeMake(640,640);
            CGImageRef frame=[generator copyCGImageAtTime:kCMTimeZero actualTime:NULL error:&error];
            NSData *jpeg=frame ? UIImageJPEGRepresentation([UIImage imageWithCGImage:frame],0.85) : nil;
            if(frame)CGImageRelease(frame);
            NSDictionary *poster=jpeg ? Upload(jpeg,@"image/jpeg",&error) : nil;
            if(!poster){dispatch_async(dispatch_get_main_queue(),^{self.busy=NO;self.choose.enabled=YES;self.navigationItem.rightBarButtonItem.enabled=YES;self.status.text=error.localizedDescription ?: PT(@"Could not create video thumbnail.",@"Nepodařilo se vytvořit náhled videa.");});return;}
            NSArray *tracks=[asset tracksWithMediaType:AVMediaTypeVideo]; CGSize size=tracks.count ? [(AVAssetTrack *)tracks[0] naturalSize] : CGSizeMake(480,480);
            if(tracks.count)size=CGRectApplyAffineTransform(CGRectMake(0,0,size.width,size.height),[(AVAssetTrack *)tracks[0] preferredTransform]).size;
            NSString *dimensions=[NSString stringWithFormat:@"%ldx%ld",(long)fabs(size.width),(long)fabs(size.height)];
            NSArray *tags=@[@[@"d",[[NSUUID UUID] UUIDString]],@[@"title",caption.length?caption:@"Vine"],@[@"published_at",[NSString stringWithFormat:@"%lld",(long long)[[NSDate date] timeIntervalSince1970]]],@[@"imeta",[@"url " stringByAppendingString:blob[@"url"]],@"m video/mp4",[@"dim " stringByAppendingString:dimensions],[@"x " stringByAppendingString:blob[@"sha256"]]],@[@"duration",[NSString stringWithFormat:@"%.3f",CMTimeGetSeconds(asset.duration)]],@[@"client",@"Revine"]];
            NSMutableArray *complete=[tags mutableCopy];
            NSMutableArray *imeta=[complete[3] mutableCopy];
            [imeta addObject:[@"image " stringByAppendingString:poster[@"url"]]];complete[3]=imeta;
            [complete addObject:@[@"thumb",poster[@"url"]]];
            [complete addObject:@[@"image",poster[@"url"]]];
            event=[RVSocial publishKind:34236 content:caption tags:complete error:&error];
        }
        dispatch_async(dispatch_get_main_queue(),^{self.busy=NO;self.choose.enabled=YES;self.navigationItem.rightBarButtonItem.enabled=YES;
            self.status.text=event ? PT(@"Published. diVine confirmed your video.",@"Publikováno. diVine potvrdilo video.") : error.localizedDescription ?: PT(@"Publication was not confirmed. Check diVine before retrying.",@"Publikování nebylo potvrzeno. Před opakováním zkontroluj diVine.");
            if(event){[[NSUserDefaults standardUserDefaults] setObject:event forKey:@"RVLastPublishedEvent"];RVLog(@"PUBLISH_CONFIRMED id=%@",event[@"id"]);[[NSFileManager defaultManager] removeItemAtURL:file error:NULL];self.video=nil;}
        });
    });
}
@end

@implementation RVPublisher
+ (void)prepareTest {
    UIViewController *root=[UIApplication sharedApplication].keyWindow.rootViewController;
    if(root.presentedViewController)return;
    RVPublishController *controller=[RVPublishController new];
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:controller];
    [root presentViewController:nav animated:YES completion:^{
        controller.caption.text=@"ReVine compatibility test - temporary";
        [controller imagePickerController:[UIImagePickerController new] didFinishPickingMediaWithInfo:@{UIImagePickerControllerMediaURL:[NSURL fileURLWithPath:@"/tmp/revine-publish-test.mp4"]}];
    }];
}
+ (void)deleteTest {
    NSDictionary *event=[[NSUserDefaults standardUserDefaults] objectForKey:@"RVLastPublishedEvent"];
    if(![RVStr(event[@"content"]) isEqual:@"ReVine compatibility test - temporary"] || ![event[@"pubkey"] isEqual:[RVAuth publicKey]])return;
    dispatch_async(dispatch_get_global_queue(0,0),^{NSError *error=nil;BOOL ok=[RVSocial deleteOwnEvent:event error:&error];
        RVLog(@"TEST_DELETE_CONFIRMED success=%d id=%@ error=%ld",ok,event[@"id"],(long)error.code);
        if(ok)[[NSUserDefaults standardUserDefaults] removeObjectForKey:@"RVLastPublishedEvent"];
    });
}
+ (void)open { UIViewController *root=[UIApplication sharedApplication].keyWindow.rootViewController; if(root.presentedViewController)return;
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:[RVPublishController new]]; nav.modalPresentationStyle=UIModalPresentationFormSheet; [root presentViewController:nav animated:YES completion:nil]; }
+ (void)install {
    [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(update) userInfo:nil repeats:YES];
}
+ (void)update {
    static UIButton *button; UIWindow *window=[UIApplication sharedApplication].keyWindow;
    BOOL visible=[RVAuth publicKey].length && window && !window.rootViewController.presentedViewController && [NSStringFromClass([window.rootViewController class]) rangeOfString:@"Registration"].location == NSNotFound;
    if(!button){button=[UIButton buttonWithType:UIButtonTypeCustom];[button setTitle:@"+" forState:UIControlStateNormal];button.backgroundColor=[UIColor colorWithRed:0 green:0.65 blue:0.48 alpha:1];button.titleLabel.font=[UIFont boldSystemFontOfSize:30];button.accessibilityLabel=PT(@"Publish video to diVine",@"Publikovat video na diVine");[button addTarget:self action:@selector(open) forControlEvents:UIControlEventTouchUpInside];}
    if(button.superview!=window)[window addSubview:button]; button.frame=CGRectMake(window.bounds.size.width/2-32,window.bounds.size.height-44,64,44);button.hidden=!visible;
}
@end
