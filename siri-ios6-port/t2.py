import ctypes,sys
lib=ctypes.CDLL(None)
dlopen=lib.dlopen; dlopen.restype=ctypes.c_void_p; dlopen.argtypes=[ctypes.c_char_p,ctypes.c_int]
dlerror=lib.dlerror; dlerror.restype=ctypes.c_char_p
oc=ctypes.CDLL("/usr/lib/libobjc.A.dylib")
oc.objc_getClass.restype=ctypes.c_void_p; oc.objc_getClass.argtypes=[ctypes.c_char_p]
h=dlopen("/System/Library/Frameworks/UIKit.framework/UIKit",2)
h=dlopen(sys.argv[1],2)
print "dlopen:", h and hex(h) or "FAILED", dlerror()
for n in ["SiriUIViewController","AFUISiriViewController","SiriUIContentButton","SUICBubbleView","SiriUIAudioRoutePickerController"]:
    print n, oc.objc_getClass(n)
