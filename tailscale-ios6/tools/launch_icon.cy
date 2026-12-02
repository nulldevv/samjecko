var bid = [NSString stringWithUTF8String:"com.ios6.tailscale"];
var app = [[SBApplicationController sharedInstance] applicationWithDisplayIdentifier:bid];
if (app) {
    print("app class: " + [app class]);
    print("bundle id: " + [app displayIdentifier]);
    print("is installed: " + [app isInstalled]);
    print("is running: " + [app isRunning]);
    [[SBUIController sharedInstance] activateApplicationFromRequester:app event:nil orientation:1 animating:YES];
}
