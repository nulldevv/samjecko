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

# 187fd6: pc = 187fda + 4 = 187fde
# r0 = 0xcd3f0 + 0x187fde = 0x2553ce
p = read_ptr(0x2553ce)
print("0x2553ce (class?):", hex(p) if p else 'None')

# 187fe6: movw r2, #56082 @ 0xdb12, movt r2, #8 -> 0x8db12
# pc at 187ff2 is 187ff2 + 4 = 187ff6
# r2 = 0x8db12 + 0x187ff6 = 0x215b08
p = read_ptr(0x215b08)
print("0x215b08 (string?):", hex(p) if p else 'None', f"str='{read_str(p)}'")

# 187fee: movw r1, #27456 @ 0x6b40, movt r1, #12 -> 0xc6b40
# pc at 187ff8 is 187ff8 + 4 = 187ffc
# r1 = 0xc6b40 + 0x187ffc = 0x24eb3c
p = read_ptr(0x24eb3c)
print("0x24eb3c (selector?):", hex(p) if p else 'None', f"str='{read_str(p)}'")
