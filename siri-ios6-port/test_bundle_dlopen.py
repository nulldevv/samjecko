import ctypes

lib = ctypes.CDLL(None)
dlopen = lib.dlopen
dlopen.restype = ctypes.c_void_p
dlopen.argtypes = [ctypes.c_char_p, ctypes.c_int]

dlerror = lib.dlerror
dlerror.restype = ctypes.c_char_p

# Test dlopen of Assistant.uibundle/Assistant
h = dlopen("/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant", 1)
print "dlopen Assistant bundle:", hex(h) if h else "FAILED"
if not h:
    print "dlerror:", dlerror()

objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')

cls1 = objc.objc_getClass("SBAssistantController")
cls2 = objc.objc_getClass("ACAssistantController")
cls3 = objc.objc_getClass("AFUISnippetController")

print "SBAssistantController:", hex(cls1) if cls1 else "NULL"
print "ACAssistantController:", hex(cls2) if cls2 else "NULL"
print "AFUISnippetController:", hex(cls3) if cls3 else "NULL"
