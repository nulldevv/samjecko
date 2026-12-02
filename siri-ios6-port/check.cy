var cls = objc_getClass("AFPreferences");
var supp_en = [cls assistantIsSupportedForLanguageCode:@"en-US" error:nil];
var supp_cs = [cls assistantIsSupportedForLanguageCode:@"cs-CZ" error:nil];

var report = "AFPreferences assistantIsSupportedForLanguageCode:\n" +
             "  en-US: " + supp_en + "\n" +
             "  cs-CZ: " + supp_cs + "\n";

[report writeToFile:@"/tmp/afpref_lang.txt" atomically:YES encoding:4 error:nil];
