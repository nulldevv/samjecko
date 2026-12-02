var conn = objc_getClass("AFConnection");
var err = new (typedef id *);
var ok = [conn assistantIsSupportedForLanguageCode:@"en-US" error:err];
var errObj = *err;
var out = "ok: " + ok + "\n";
out += "errObj: " + (errObj ? [errObj description] : "NONE") + "\n";
out += "userInfo: " + (errObj ? [[errObj userInfo] description] : "NONE") + "\n";
[out writeToFile:@"/tmp/afconn_err.txt" atomically:YES encoding:4 error:nil];
