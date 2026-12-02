var p = [AFPreferences sharedPreferences];
[p _preferencesDidChangeExternally];
[p synchronize];

var out = "assistantIsEnabled: " + [p assistantIsEnabled] + "\n";
out += "dictationIsEnabled: " + [p dictationIsEnabled] + "\n";

var ac = [objc_getClass("SBAssistantController") sharedInstance];
var pc = [ac pluginController];
out += "pluginController: " + pc + "\n";
if (pc) {
    out += "deviceSupported: " + [pc deviceSupported] + "\n";
    out += "preferenceEnabled: " + [pc preferenceEnabled] + "\n";
    out += "supportedAndEnabled: " + [pc supportedAndEnabled] + "\n";
}

[out writeToFile:@"/tmp/pref_check_after.txt" atomically:YES encoding:4 error:nil];
