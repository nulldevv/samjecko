var b = [NSBundle bundleWithPath:@"/System/Library/SpringBoardPlugins/Assistant.uibundle"];
var isLoaded = [b isLoaded];
var ac = [objc_getClass("SBAssistantController") sharedInstance];
var pLoaded = [ac _isPluginLoaded];
var supp = [ac pluginSupportedAndEnabled];
var pc = [ac pluginController];

var out = "bundle isLoaded: " + isLoaded + "\n";
out += "ac _isPluginLoaded: " + pLoaded + "\n";
out += "pluginSupportedAndEnabled: " + supp + "\n";
out += "pluginController: " + pc + "\n";
if (pc) {
    out += "pc supportedAndEnabled: " + [pc supportedAndEnabled] + "\n";
}

var pm = [objc_getClass("SBUIPluginManager") sharedInstance];
var evtRes = [pm handleActivationEvent:1];
out += "handleActivationEvent 1: " + evtRes + "\n";

[out writeToFile:@"/tmp/live_test.txt" atomically:YES encoding:4 error:nil];
