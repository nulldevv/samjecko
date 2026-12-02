with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

def vm_to_file(vm):
    if 0x1000 <= vm < 0x214000:
        return vm - 0x1000
    if 0x214000 <= vm < 0x271000:
        return 0x213000 + (vm - 0x214000)
    return None

fo = vm_to_file(0x266aa4)
print("bytes at 0x266aa4:", buf[fo:fo+32])
# Might be CFString
import struct
isa, info, data_p, length = struct.unpack('<IIII', buf[fo:fo+16])
fo_d = vm_to_file(data_p)
if fo_d:
    print("CFString:", buf[fo_d:fo_d+length].decode('latin1', 'ignore'))
