import ctypes

cf = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/Foundation.framework/Foundation')
objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')

# target2 function at 0x35ebf998 + 1 (thumb)
fn_type = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p)
fn = fn_type(0x35ebf999)

cfstr = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation').__CFStringMakeConstantString

langs = ["en-US", "en_US", "en", "cs-CZ", "de-DE", "fr-FR"]
for l in langs:
    s = cfstr(l)
    res = fn(s)
    print "fn(%s): %d" % (l, res)
