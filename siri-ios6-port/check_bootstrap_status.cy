var ac = [objc_getClass("SBAssistantController") sharedInstance];
var loaded = [ac _isPluginLoaded];
var supp = [ac pluginSupportedAndEnabled];
var pc = [ac pluginController];

var out = "ac: " + ac + "\n";
out += "_isPluginLoaded: " + loaded + "\n";
out += "pluginSupportedAndEnabled: " + supp + "\n";
out += "pluginController: " + pc + "\n";
if (pc) {
    out += "pc supportedAndEnabled: " + [pc supportedAndEnabled] + "\n";
}

var conn = objc_getClass("AFConnection");
var err = new (typedef id *);
var connSupp = [conn assistantIsSupportedForLanguageCode:@"en-US" error:err];
out += "AFConnection en-US supported: " + connSupp + "\n";

[out writeToFile:@"/tmp/bootstrap_status.txt" atomically:YES encoding:4 error:nil];
