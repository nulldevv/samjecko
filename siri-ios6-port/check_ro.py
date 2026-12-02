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

# 0x246c04 in vm:
# Method list at 0x246bf8
fo_ml = vm_to_file(0x246bf8)
entsize = struct.unpack('<I', buf[fo_ml:fo_ml+4])[0] & 0xffff
count = struct.unpack('<I', buf[fo_ml+4:fo_ml+8])[0]
print(f"Method count: {count}, entsize: {entsize}")
for i in range(count):
    m = fo_ml + 8 + i * entsize
    np = struct.unpack('<I', buf[m:m+4])[0]
    imp = struct.unpack('<I', buf[m+8:m+12])[0]
    print(f"  {read_str(np)} -> {hex(imp)}")
