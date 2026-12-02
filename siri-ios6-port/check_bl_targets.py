import ctypes

lib = ctypes.CDLL(None)
class Dl_info(ctypes.Structure):
    _fields_ = [
        ("dli_fname", ctypes.c_char_p),
        ("dli_fbase", ctypes.c_void_p),
        ("dli_sname", ctypes.c_char_p),
        ("dli_saddr", ctypes.c_void_p)
    ]

# 0x35ebbec8:
# pc at +12 is 0x35ebbed4. BL instruction at 0x35ebbed0 is 0c f0 e4 ee
# Let's decode BL offset:
# Thumb BL:
# opcode1: 0xf00c -> S = 0, imm10 = 0x00c
# opcode2: 0xeee4 -> J1 = 1, J2 = 0, imm11 = 0x6e4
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

target1 = decode_bl(0x35ebbed4, 0xf00c, 0xeee4)
target2 = decode_bl(0x35ebbedc, 0xf003, 0xfd5c)
print "target1:", hex(target1)
print "target2:", hex(target2)

for t in [target1, target2]:
    info = Dl_info()
    lib.dladdr(t, ctypes.byref(info))
    print "%x: %s in %s" % (t, info.dli_sname, info.dli_fname)
