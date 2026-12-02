import ctypes

def decode_bl(pc, w1, w2):
    s = (w1 >> 10) & 1
    imm10 = w1 & 0x3ff
    j1 = (w2 >> 13) & 1
    j2 = (w2 >> 11) & 1
    imm11 = w2 & 0x7ff
    i1 = ~(j1 ^ s) & 1
    i2 = ~(j2 ^ s) & 1
    offset = (s << 24) | (i1 << 23) | (i2 << 22) | (imm10 << 12) | (imm11 << 1)
    if s: offset -= (1 << 25)
    return pc + 4 + offset

pc = 0x35ebf998 + 22
target = decode_bl(pc, 0xf009, 0xe8e0)
print "target:", hex(target)

lib = ctypes.CDLL(None)
class Dl_info(ctypes.Structure):
    _fields_ = [
        ("dli_fname", ctypes.c_char_p),
        ("dli_fbase", ctypes.c_void_p),
        ("dli_sname", ctypes.c_char_p),
        ("dli_saddr", ctypes.c_void_p)
    ]
info = Dl_info()
lib.dladdr(target, ctypes.byref(info))
print "Target name: %s in %s" % (info.dli_sname, info.dli_fname)

# Let's inspect the instructions of the caller
# What arguments were passed?
# r0, r1 before blx
