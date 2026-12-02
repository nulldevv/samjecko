var p = [AFPreferences sharedPreferences];
var out = "AFPreferences:\n";
out += "assistantIsEnabled: " + [p assistantIsEnabled] + "\n";
out += "dictationIsEnabled: " + [p dictationIsEnabled] + "\n";
out += "assistantIsSupported: " + [p assistantIsSupported] + "\n";
out += "dictationIsSupported: " + [p dictationIsSupported] + "\n";
out += "languageCode: " + [p languageCode] + "\n";
out += "outputVoice: " + [p outputVoice] + "\n";
[out writeToFile:@"/tmp/afpref_status.txt" atomically:YES encoding:4 error:nil];
