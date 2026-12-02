import ctypes

lib = ctypes.CDLL(None)
class Dl_info(ctypes.Structure):
    _fields_ = [
        ("dli_fname", ctypes.c_char_p),
        ("dli_fbase", ctypes.c_void_p),
        ("dli_sname", ctypes.c_char_p),
        ("dli_saddr", ctypes.c_void_p)
    ]

info = Dl_info()
res = lib.dladdr(0x3b824458, ctypes.byref(info))
print "dladdr 0x3b824458 res:", res
print "fname:", info.dli_fname
print "fbase:", hex(info.dli_fbase) if info.dli_fbase else None
print "sname:", info.dli_sname

res2 = lib.dladdr(0x332a707d, ctypes.byref(info))
print "\ndladdr 0x332a707d res:", res2
print "fname:", info.dli_fname
print "fbase:", hex(info.dli_fbase) if info.dli_fbase else None
print "sname:", info.dli_sname
