var ac = [objc_getClass("SBAssistantController") sharedInstance];
var pc = [ac pluginController];
var out = "ac: " + ac + "\n";
out += "pc: " + pc + "\n";
if (pc) {
    out += "pc class: " + [pc class] + "\n";
    out += "supportedAndEnabled: " + [pc supportedAndEnabled] + "\n";
    out += "deviceSupported: " + [pc deviceSupported] + "\n";
    out += "preferenceEnabled: " + [pc preferenceEnabled] + "\n";
}
[out writeToFile:@"/tmp/inspect_ac.txt" atomically:YES encoding:4 error:nil];
