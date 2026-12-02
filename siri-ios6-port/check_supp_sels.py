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

# 15b896: r0 = 0x352e + (15<<16) = 0xf352e
# pc at 15b89e is 15b89e + 4 = 15b8a2
# target = 0xf352e + 0x15b8a2 = 0x24edd0
p1 = read_ptr(0x24edd0)
print("sel1 at 15b8a0:", read_str(p1) if p1 else 'None')

# 15b8a8: r1 = 0x89a0 + (15<<16) = 0xf89a0
# pc at 15b8b0 is 15b8b0 + 4 = 15b8b4
# target = 0xf89a0 + 0x15b8b4 = 0x254254
p2 = read_ptr(0x254254)
print("sel2 at 15b8b2:", read_str(p2) if p2 else 'None')
