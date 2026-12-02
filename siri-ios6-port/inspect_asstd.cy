var smCls = objc_getClass("ADSpeechManager");
var ccCls = objc_getClass("ADCommandCenter");
var sm = smCls ? [smCls sharedSpeechManager] : nil;
var cc = ccCls ? [ccCls sharedCommandCenter] : nil;

var out = "sm: " + sm + "\n";
out += "cc: " + cc + "\n";

if (sm) {
    out += "sm.isRecording: " + [sm isRecording] + "\n";
    out += "sm.voiceController: " + [sm valueForKey:@"_voiceController"] + "\n";
}

[out writeToFile:@"/tmp/asstd_status.txt" atomically:YES encoding:4 error:nil];
