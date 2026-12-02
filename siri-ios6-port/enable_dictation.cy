var p = [AFPreferences sharedPreferences];
[p setDictationIsEnabled:YES];
[p synchronize];
var out = "dictationIsEnabled after: " + [p dictationIsEnabled] + "\n";
[out writeToFile:@"/tmp/dict_set.txt" atomically:YES encoding:4 error:nil];
