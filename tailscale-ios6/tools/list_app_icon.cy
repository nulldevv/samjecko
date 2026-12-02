var bid = [NSString stringWithUTF8String:"com.ios6.tailscale"];
var icon = [[[objc_getClass("SBIconController") sharedInstance] model] applicationIconForDisplayIdentifier:bid];
var sels = [];
for (var k in icon) {
    sels.push(k);
}
var str = [NSString stringWithUTF8String:sels.join("\n")];
[str writeToFile:'/tmp/app_icon_sels.txt' atomically:YES];
