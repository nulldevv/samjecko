var pm = [objc_getClass("SBUIPluginManager") sharedInstance];
var res = [pm handleActivationEvent:1];
var out = "handleActivationEvent 1: " + res + "\n";
var ac = [objc_getClass("SBAssistantController") sharedInstance];
out += "_isPluginLoaded: " + [ac _isPluginLoaded] + "\n";
out += "pluginSupportedAndEnabled: " + [ac pluginSupportedAndEnabled] + "\n";
out += "pluginController: " + [ac pluginController] + "\n";
[out writeToFile:@"/tmp/act_out.txt" atomically:YES encoding:4 error:nil];
