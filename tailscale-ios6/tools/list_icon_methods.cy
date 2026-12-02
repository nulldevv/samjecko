var sels = [];
for (var k in [objc_getClass("SBIconController") sharedInstance]) {
    if (k.indexOf("launch") != -1 || k.indexOf("open") != -1 || k.indexOf("tap") != -1 || k.indexOf("icon") != -1) {
        sels.push(k);
    }
}
var str = [NSString stringWithUTF8String:sels.join("\n")];
[str writeToFile:'/tmp/icon_sels.txt' atomically:YES];
