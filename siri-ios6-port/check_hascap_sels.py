with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct

def vm_to_file(vm):
    if 0x1000 <= vm < 0x214000:
        return vm - 0x1000
    if 0x214000 <= vm < 0x271000:
        return 0x213000 + (vm - 0x214000)
    return None

def read_str(vm):
    fo = vm_to_file(vm)
    if fo is not None:
        end = buf.find(b'\0', fo)
        return buf[fo:end].decode('latin1', 'ignore')
    return ''

def read_ptr(vm):
    fo = vm_to_file(vm)
    if fo is not None and fo + 4 <= len(buf):
        return struct.unpack('<I', buf[fo:fo+4])[0]
    return None

# 9e29a: r1 = 0xaa8 + (27<<16) = 0x1b0aa8
# pc = 9e2a4 + 4 = 9e2a8 -> r1 = 0x1b0aa8 + 0x9e2a8 = 0x24ed50
p1 = read_ptr(0x24ed50)
print("sel1:", read_str(p1) if p1 else 'None')

# 9e2b0: r1 = 0xb74 + (27<<16) = 0x1b0b74
# pc = 9e2c0 + 4 = 9e2c4 -> r1 = 0x1b0b74 + 0x9e2c4 = 0x24ee38
# 9e2b8: r0 = 0x70da + (27<<16) = 0x1b70da
# pc = 9e2c2 + 4 = 9e2c6 -> r0 = 0x1b70da + 0x9e2c6 = 0x2553a0
p2 = read_ptr(0x24ee38)
p_cls = read_ptr(0x2553a0)
print("sel2:", read_str(p2) if p2 else 'None')

# 9e2ce: r0 = 0xbfa + (27<<16) = 0x1b0bfa
# pc = 9e2d6 + 4 = 9e2da -> r1 = 0x1b0bfa + 0x9e2da = 0x24eed4
p3 = read_ptr(0x24eed4)
print("sel3:", read_str(p3) if p3 else 'None')

# 9e2e6: r0 = 0xa62 + (27<<16) = 0x1b0a62
# pc = 9e2ee + 4 = 9e2f2 -> r1 = 0x1b0a62 + 0x9e2f2 = 0x24ed54
p4 = read_ptr(0x24ed54)
print("sel4:", read_str(p4) if p4 else 'None')
