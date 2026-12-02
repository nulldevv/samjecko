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

fo = vm_to_file(0x2156d8)
p1 = struct.unpack('<I', buf[fo:fo+4])[0]
print(f"0x2156d8 -> {hex(p1)}")
fo2 = vm_to_file(p1)
if fo2:
    p2 = struct.unpack('<I', buf[fo2:fo2+4])[0]
    print(f"  deref -> {hex(p2)}")
    fo3 = vm_to_file(p2)
    if fo3:
        print(f"    deref2 -> {hex(struct.unpack('<I', buf[fo3:fo3+4])[0])}")
        print(f"    string? '{read_str(p2)}'")
