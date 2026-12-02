var pm = [objc_getClass("SBUIPluginManager") sharedInstance];
var pcls = [pm loadPluginNamed:@"Assistant"];
var out = "loadPluginNamed Assistant: " + pcls + "\n";
if (pcls) {
    out += "pcls name: " + [pcls description] + "\n";
    out += "isSubclass: " + [pcls isSubclassOfClass:objc_getClass("SBUIPluginController")] + "\n";
}
[out writeToFile:@"/tmp/load_plugin_named.txt" atomically:YES encoding:4 error:nil];
