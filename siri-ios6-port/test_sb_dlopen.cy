var h = dlopen("/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant", 1);
var err = dlerror();
var errStr = err ? [NSString stringWithUTF8String:err] : "NONE";
var out = "dlopen: " + h + "\n";
out += "dlerror: " + errStr + "\n";
[out writeToFile:@"/tmp/sb_dlopen.txt" atomically:YES encoding:4 error:nil];
