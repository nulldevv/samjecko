var smCls = objc_getClass("ADSpeechManager");

var m_start = class_getInstanceMethod(smCls, @selector(startSpeechCaptureWithURL:isDictation:));
var orig_start = method_getImplementation(m_start);
var hook_start = new Functor(function(self, _cmd, url, dictation) {
    var str = "[speech] startSpeechCaptureWithURL: " + url + " dictation=" + dictation + "\n";
    var data = [str dataUsingEncoding:4];
    var h = [NSFileHandle fileHandleForWritingAtPath:@"/tmp/speech.log"];
    if (h) { [h seekToEndOfFile]; [h writeData:data]; [h closeFile]; }
    return orig_start(self, _cmd, url, dictation);
}, "v@:@@c");
method_setImplementation(m_start, hook_start);

var m_stop = class_getInstanceMethod(smCls, @selector(_recordingStoppedWithError:shouldPlayAlert:endpointMode:));
var orig_stop = method_getImplementation(m_stop);
var hook_stop = new Functor(function(self, _cmd, err, alert, mode) {
    var str = "[speech] _recordingStoppedWithError: " + err + " alert=" + alert + " mode=" + mode + "\n";
    var data = [str dataUsingEncoding:4];
    var h = [NSFileHandle fileHandleForWritingAtPath:@"/tmp/speech.log"];
    if (h) { [h seekToEndOfFile]; [h writeData:data]; [h closeFile]; }
    return orig_stop(self, _cmd, err, alert, mode);
}, "v@:@ci");
method_setImplementation(m_stop, hook_stop);

var m_fail = class_getInstanceMethod(smCls, @selector(_tellDelegateSpeechFailedWithError:));
var orig_fail = method_getImplementation(m_fail);
var hook_fail = new Functor(function(self, _cmd, err) {
    var str = "[speech] _tellDelegateSpeechFailedWithError: " + err + "\n";
    var data = [str dataUsingEncoding:4];
    var h = [NSFileHandle fileHandleForWritingAtPath:@"/tmp/speech.log"];
    if (h) { [h seekToEndOfFile]; [h writeData:data]; [h closeFile]; }
    return orig_fail(self, _cmd, err);
}, "v@:@");
method_setImplementation(m_fail, hook_fail);

var m_cancel = class_getInstanceMethod(smCls, @selector(_cancelRecordingWithError:));
var orig_cancel = method_getImplementation(m_cancel);
var hook_cancel = new Functor(function(self, _cmd, err) {
    var str = "[speech] _cancelRecordingWithError: " + err + "\n";
    var data = [str dataUsingEncoding:4];
    var h = [NSFileHandle fileHandleForWritingAtPath:@"/tmp/speech.log"];
    if (h) { [h seekToEndOfFile]; [h writeData:data]; [h closeFile]; }
    return orig_cancel(self, _cmd, err);
}, "v@:@");
method_setImplementation(m_cancel, hook_cancel);

var m_buf = class_getInstanceMethod(smCls, @selector(voiceControllerRecordBufferAvailable:));
if (m_buf) {
    var orig_buf = method_getImplementation(m_buf);
    var hook_buf = new Functor(function(self, _cmd, vc, buf) {
        var str = "[speech] buffer received!\n";
        var data = [str dataUsingEncoding:4];
        var h = [NSFileHandle fileHandleForWritingAtPath:@"/tmp/speech.log"];
        if (h) { [h seekToEndOfFile]; [h writeData:data]; [h closeFile]; }
        return orig_buf(self, _cmd, vc, buf);
    }, "v@:@@");
    method_setImplementation(m_buf, hook_buf);
}

[@"[hook] Speech hooks installed!\n" writeToFile:@"/tmp/speech.log" atomically:YES encoding:4 error:nil];
