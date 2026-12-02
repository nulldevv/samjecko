import ctypes,sys
lib=ctypes.CDLL(None)
dlopen=lib.dlopen; dlopen.restype=ctypes.c_void_p; dlopen.argtypes=[ctypes.c_char_p,ctypes.c_int]
dlerror=lib.dlerror; dlerror.restype=ctypes.c_char_p
sys.stdout.flush()
for p in ["/System/Library/Frameworks/UIKit.framework/UIKit","/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices","/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI","/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant"]:
    print p
    sys.stdout.flush()
    h=dlopen(p,2)
    print "  ->", h, dlerror()
    sys.stdout.flush()
