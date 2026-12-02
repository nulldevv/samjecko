with open('/tmp/Assistant', 'rb') as f:
    buf = f.read()

import struct

def read_str(vm):
    end = buf.find(b'\0', vm)
    return buf[vm:end].decode('latin1', 'ignore')

# 1b50: r6 = 0x4182 + (5<<16) = 0x54182
# pc = 1b56 + 4 = 1b5a -> r6 = 0x54182 + 0x1b5a = 0x55cdc
# 0x55cdc is a classref in __objc_classrefs
# Let's read the pointer at 0x55cdc
cls_ptr = struct.unpack('<I', buf[0x55cdc:0x55cdc+4])[0]
print(f"0x55cdc -> {hex(cls_ptr)}")
# Read class name (in class_ro_t, offset 16)
data_p = struct.unpack('<I', buf[cls_ptr+16:cls_ptr+20])[0]
name_p = struct.unpack('<I', buf[data_p+16:data_p+20])[0]
print(f"Class name: '{read_str(name_p)}'")

# Also check class at 0x55cd8 (Check 3)
cls_ptr3 = struct.unpack('<I', buf[0x55cd8:0x55cd8+4])[0]
print(f"0x55cd8 -> {hex(cls_ptr3)}")
data_p3 = struct.unpack('<I', buf[cls_ptr3+16:cls_ptr3+20])[0]
name_p3 = struct.unpack('<I', buf[data_p3+16:data_p3+20])[0]
print(f"Class name 3: '{read_str(name_p3)}'")
