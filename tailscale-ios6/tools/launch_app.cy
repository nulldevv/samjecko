var bid = [NSString stringWithUTF8String:"com.ios6.tailscale"];
var model = [[objc_getClass("SBIconController") sharedInstance] model];
var icon = [model applicationIconForDisplayIdentifier:bid];
if (icon) {
    [icon launch];
    var str = [NSString stringWithUTF8String:"LAUNCHED!"];
    [str writeToFile:'/tmp/launch_result.txt' atomically:YES];
} else {
    var str = [NSString stringWithUTF8String:"ICON NOT FOUND"];
    [str writeToFile:'/tmp/launch_result.txt' atomically:YES];
}
