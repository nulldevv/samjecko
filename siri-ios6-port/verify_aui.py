import ctypes

lib = ctypes.CDLL(None)
dlopen = lib.dlopen
dlopen.restype = ctypes.c_void_p
dlopen.argtypes = [ctypes.c_char_p, ctypes.c_int]

dlopen("/System/Library/Frameworks/Foundation.framework/Foundation", 1)
h = dlopen("/tmp/AssistantUI.rebased", 1)
print "dlopen:", hex(h) if h else "FAILED"

objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')

cls = objc.objc_getClass("AFUISnippetController")
print "objc_getClass AFUISnippetController:", hex(cls) if cls else "NULL"

bundle_cls = objc.objc_getClass("NSBundle")
print "objc_getClass NSBundle:", hex(bundle_cls) if bundle_cls else "NULL"
sel = objc.sel_registerName("assistantUILocalizedStringForKey:table:")
m = objc.class_getInstanceMethod(bundle_cls, sel)
print "assistantUILocalizedStringForKey:table: method:", hex(m) if m else "NULL"
