var p = [AFPreferences sharedPreferences];
var out = "AFPreferences:\n";
out += "assistantIsEnabled: " + [p assistantIsEnabled] + "\n";
out += "dictationIsEnabled: " + [p dictationIsEnabled] + "\n";
out += "whitelistedLanguages: " + [p whitelistedLanguages] + "\n";
[out writeToFile:@"/tmp/afpref_status.txt" atomically:YES encoding:4 error:nil];
