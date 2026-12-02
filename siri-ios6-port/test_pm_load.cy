var pm = [objc_getClass("SBUIPluginManager") sharedInstance];
var ac = [objc_getClass("SBAssistantController") sharedInstance];

var out = "loadedUIPlugins: " + [pm loadedUIPlugins] + "\n";
out += "loadedUIPluginHosts: " + [pm loadedUIPluginHosts] + "\n";

var res = [pm loadUIPluginNamed:@"Assistant" withHost:ac];
out += "loadUIPluginNamed: " + res + "\n";
out += "loadedUIPlugins after: " + [pm loadedUIPlugins] + "\n";
out += "ac pluginController: " + [ac pluginController] + "\n";

[out writeToFile:@"/tmp/pm_load_test.txt" atomically:YES encoding:4 error:nil];
