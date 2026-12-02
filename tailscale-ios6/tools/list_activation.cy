var sels = [];
for (var k in [SBUIController sharedInstance]) {
    if (k.indexOf("activate") != -1 || k.indexOf("launch") != -1 || k.indexOf("Application") != -1) {
        sels.push(k);
    }
}
var str = [NSString stringWithUTF8String:sels.join("\n")];
[str writeToFile:'/tmp/sels.txt' atomically:YES];
