var bid = [NSString stringWithUTF8String:"com.ios6.tailscale"];
var app = [[SBApplicationController sharedInstance] applicationWithDisplayIdentifier:bid];
if (app) {
    [[SBUIController sharedInstance] activateApplicationAnimated:app];
}
