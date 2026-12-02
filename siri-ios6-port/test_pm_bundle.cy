var pm = [objc_getClass("SBUIPluginManager") sharedInstance];
var dir = [pm springBoardPluginsDirectory];
var out = "springBoardPluginsDirectory: " + dir + "\n";

var b = [NSBundle bundleWithPath:@"/System/Library/SpringBoardPlugins/Assistant.uibundle"];
var resBundle = [pm loadPluginBundle:b];
out += "loadPluginBundle: " + resBundle + "\n";

var resNamed = [pm loadPluginNamed:@"Assistant"];
out += "loadPluginNamed: " + resNamed + "\n";

[out writeToFile:@"/tmp/pm_bundle_res.txt" atomically:YES encoding:4 error:nil];
