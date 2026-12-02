import ctypes

asst = ctypes.cdll.LoadLibrary('/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices')
print "Loaded AssistantServices:", asst

class Dl_info(ctypes.Structure):
    _fields_ = [
        ("dli_fname", ctypes.c_char_p),
        ("dli_fbase", ctypes.c_void_p),
        ("dli_sname", ctypes.c_char_p),
        ("dli_saddr", ctypes.c_void_p)
    ]

lib = ctypes.CDLL(None)
objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')

cls = objc.objc_getClass("AFPreferences")
sel = objc.sel_registerName("dictationIsEnabled")
method = objc.class_getInstanceMethod(cls, sel)
imp = objc.method_getImplementation(method)
print "dictationIsEnabled IMP:", hex(imp)

info = Dl_info()
res = lib.dladdr(imp, ctypes.byref(info))
print "fname:", info.dli_fname
print "fbase:", hex(info.dli_fbase) if info.dli_fbase else None
print "sname:", info.dli_sname
print "saddr:", hex(info.dli_saddr) if info.dli_saddr else None
