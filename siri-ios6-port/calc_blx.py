import ctypes

pc = 0x35ebf998 + 22 # = 0x35ebf9ae
# halfword 1: 0xf009 -> S = 0, imm10 = 0x009
# halfword 2: 0xe8e0 -> bit 12 = 0 (BLX to ARM)
# H = bit 0? No, in BLX (encoding T2):
# imm10H = w1 & 0x3ff = 9
# imm10L = (w2 & 0x7fe) >> 1
# J1 = (w2 >> 13) & 1, J2 = (w2 >> 11) & 1
# I1 = ~(J1 ^ S) & 1, I2 = ~(J2 ^ S) & 1
s = 0
imm10 = 0x009
j1 = (0xe8e0 >> 13) & 1 # 7
j2 = (0xe8e0 >> 11) & 1 # 1
imm10L = (0xe8e0 & 0x7fe) # 0x0e0
i1 = ~(j1 ^ s) & 1
i2 = ~(j2 ^ s) & 1
offset = (s << 24) | (i1 << 23) | (i2 << 22) | (imm10 << 12) | (imm10L)
align_pc = (pc + 4) & ~3 # 0x35ebf9b0 & ~3 = 0x35ebf9b0
target = align_pc + offset
print "ARM target:", hex(target)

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
