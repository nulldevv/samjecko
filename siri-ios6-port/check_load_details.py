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

def get_class_name(cls_ref):
    data_ptr = read_ptr(cls_ref + 16)
    if data_ptr:
        name_ptr = read_ptr(data_ptr + 16)
        if name_ptr:
            return read_str(name_ptr)
    return f'UnknownClass_{hex(cls_ref)}'

# 15c4a6: r0 = 0x8e20 + (15<<16) = 0xf8e20
# pc = 15c4b0 + 4 = 15c4b4 -> r0 = 0xf8e20 + 0x15c4b4 = 0x2552d4
# 15c49e: r1 = 0x241e + (15<<16) = 0xf241e
# pc = 15c4ae + 4 = 15c4b2 -> r1 = 0xf241e + 0x15c4b2 = 0x24e8d0
p_cls = read_ptr(0x2552d4)
p_sel1 = read_ptr(0x24e8d0)
print("15c4a6 class:", get_class_name(p_cls) if p_cls else 'None')
print("15c49e sel1:", read_str(p_sel1) if p_sel1 else 'None')

# 15c4c4: r1 = 0x266e + (15<<16) = 0xf266e
# pc = 15c4ce + 4 = 15c4d2 -> r1 = 0xf266e + 0x15c4d2 = 0x24eb40
# 15c4bc: r2 = 0x920c + (11<<16) = 0xb920c
# pc = 15c4c8 + 4 = 15c4cc -> r2 = 0xb920c + 0x15c4cc = 0x2156d8
p_sel2 = read_ptr(0x24eb40)
p_arg2 = read_ptr(0x2156d8)
print("15c4c4 sel2:", read_str(p_sel2) if p_sel2 else 'None')
print("15c4bc arg2:", hex(p_arg2) if p_arg2 else 'None', f"str='{read_str(p_arg2)}'")

# 15c4f2: sel3
# r1 = 0x7d94 + (15<<16) = 0xf7d94
# pc = 15c500 + 4 = 15c504 -> r1 = 0xf7d94 + 0x15c504 = 0x254298
# 15c4fc: arg3 (plugin name)
# r2 = 0x7a42 + (16<<16) = 0x107a42
# pc = 15c506 + 4 = 15c50a -> r2 = 0x107a42 + 0x15c50a = 0x263f4c
p_sel3 = read_ptr(0x254298)
print("15c4f2 sel3:", read_str(p_sel3) if p_sel3 else 'None')
# Check CFString at 0x263f4c
fo = vm_to_file(0x263f4c)
isa, info, data_p, length = struct.unpack('<IIII', buf[fo:fo+16])
print("15c4fc arg3 string:", read_str(data_p))
