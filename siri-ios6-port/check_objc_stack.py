import ctypes

lib = ctypes.CDLL(None)
class Dl_info(ctypes.Structure):
    _fields_ = [
        ("dli_fname", ctypes.c_char_p),
        ("dli_fbase", ctypes.c_void_p),
        ("dli_sname", ctypes.c_char_p),
        ("dli_saddr", ctypes.c_void_p)
    ]

for addr in [0x3b1cff9c, 0x3b1ccb90, 0x3b1ccab8, 0x3b1c4bf4, 0x3b1c43d0]:
    info = Dl_info()
    lib.dladdr(addr, ctypes.byref(info))
    print "%x: %s in %s" % (addr, info.dli_sname, info.dli_fname)
