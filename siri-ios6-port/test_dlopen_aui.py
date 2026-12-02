import ctypes

lib = ctypes.CDLL(None)
dlopen = lib.dlopen
dlopen.restype = ctypes.c_void_p
dlopen.argtypes = [ctypes.c_char_p, ctypes.c_int]

dlerror = lib.dlerror
dlerror.restype = ctypes.c_char_p

path = "/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI"
h = dlopen(path, 1) # RTLD_LAZY
print "dlopen:", hex(h) if h else "FAILED"
if not h:
    err = dlerror()
    print "dlerror:", err
