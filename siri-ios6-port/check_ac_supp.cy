var ac = [objc_getClass("SBAssistantController") sharedInstance];
var pc = [ac pluginController];

var out = "pluginController: " + pc + "\n";
if (pc) {
    out += "deviceSupported: " + [pc deviceSupported] + "\n";
    out += "preferenceEnabled: " + [pc preferenceEnabled] + "\n";
    out += "supportedAndEnabled: " + [pc supportedAndEnabled] + "\n";
    out += "languageCode: " + [pc languageCode] + "\n";
}

var conn = objc_getClass("AFConnection");
if (conn) {
    var err = new (typedef id *);
    var supp_us = [conn assistantIsSupportedForLanguageCode:@"en-US" error:err];
    out += "AFConnection en-US supported: " + supp_us + "\n";
    if (pc && [pc languageCode]) {
        var supp_cur = [conn assistantIsSupportedForLanguageCode:[pc languageCode] error:err];
        out += "AFConnection cur lang (" + [pc languageCode] + ") supported: " + supp_cur + "\n";
    }
}

[out writeToFile:@"/tmp/ac_supp_status.txt" atomically:YES encoding:4 error:nil];
