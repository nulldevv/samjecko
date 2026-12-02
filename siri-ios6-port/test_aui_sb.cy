var h = dlopen("/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI", 2);
var err = dlerror();
var errStr = err ? [NSString stringWithUTF8String:err] : "NONE";
var out = "aui dlopen: " + h + "\n";
out += "aui dlerror: " + errStr + "\n";
[out writeToFile:@"/tmp/sb_aui_dlopen.txt" atomically:YES encoding:4 error:nil];
