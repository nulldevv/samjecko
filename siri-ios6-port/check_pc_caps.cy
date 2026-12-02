var pc = [objc_getClass("SBPlatformController") sharedInstance];
var caps = [pc enabledCapabilities];
var out = "enabledCapabilities: " + [caps description] + "\n";
out += "hasCapability assistant: " + [pc hasCapability:@"assistant"] + "\n";
out += "hasCapability dictation: " + [pc hasCapability:@"dictation"] + "\n";
[out writeToFile:@"/tmp/pc_caps.txt" atomically:YES encoding:4 error:nil];
