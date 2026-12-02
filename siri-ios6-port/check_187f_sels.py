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

# 187fa6: pc = 187fa6 + 4 + 4 = 187fae
# r1 = 0xc2dc + (12 << 16) = 0xcc2dc
# 0xcc2dc + 0x187fb0 + 4 = 0x254290
for pc_off, imm in [(0x187fb0, 0xcc2dc), (0x187fc0, 0xcc294), (0x187fd6, 0xcd3f0), (0x187fda, 0x6b5a + (12<<16))]:
    target = (imm + pc_off + 4) & 0xffffffff
    p = read_ptr(target)
    print(f"target {hex(target)}: ptr={hex(p) if p else 'None'}, str='{read_str(p) if p else ''}'")
