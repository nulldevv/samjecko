var ac = [objc_getClass("SBAssistantController") sharedInstance];
var pc = [ac pluginController];
var out = "pc: " + pc + "\n";
if (pc) {
    out += "supportedAndEnabled: " + [pc supportedAndEnabled] + "\n";
    out += "spokenLanguageCode: " + [pc spokenLanguageCode] + "\n";
}
[out writeToFile:@"/tmp/pc_supp.txt" atomically:YES encoding:4 error:nil];
