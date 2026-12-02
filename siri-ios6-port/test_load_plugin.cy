var ac = [objc_getClass("SBAssistantController") sharedInstance];
var before = [ac _isPluginLoaded];
[ac _loadPlugin];
var after = [ac _isPluginLoaded];
var out = "Before: " + before + ", After: " + after + "\n";
var supp = [ac pluginSupportedAndEnabled];
out += "pluginSupportedAndEnabled: " + supp + "\n";

var b = [NSBundle bundleWithPath:@"/System/Library/SpringBoardPlugins/Assistant.uibundle"];
out += "bundle isLoaded: " + [b isLoaded] + "\n";
out += "bundle principalClass: " + [b principalClass] + "\n";

[out writeToFile:@"/tmp/load_plugin_test.txt" atomically:YES encoding:4 error:nil];
