import ctypes
import struct

off = struct.unpack('<i', (ctypes.c_char * 4).from_address(0x35ec8b72 + 12))[0]
target_ptr = 0x35ec8b72 + 8 + off
print "target_ptr:", hex(target_ptr)
real_fn = (ctypes.c_void_p).from_address(target_ptr).value
print "real_fn:", hex(real_fn)

lib = ctypes.CDLL(None)
class Dl_info(ctypes.Structure):
    _fields_ = [
        ("dli_fname", ctypes.c_char_p),
        ("dli_fbase", ctypes.c_void_p),
        ("dli_sname", ctypes.c_char_p),
        ("dli_saddr", ctypes.c_void_p)
    ]
info = Dl_info()
lib.dladdr(real_fn, ctypes.byref(info))
print "Real function name: %s in %s" % (info.dli_sname, info.dli_fname)
