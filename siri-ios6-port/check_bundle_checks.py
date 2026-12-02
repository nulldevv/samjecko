with open('/tmp/Assistant', 'rb') as f:
    buf = f.read()

import struct

def vm_to_file(vm):
    return vm # For this dylib, text vmaddr = 0, so vm == fileoff!

def read_str(vm):
    end = buf.find(b'\0', vm)
    return buf[vm:end].decode('latin1', 'ignore')

def read_ptr(vm):
    if vm + 4 <= len(buf):
        return struct.unpack('<I', buf[vm:vm+4])[0]
    return None

# 1b44: r0 = 0x2ea4 + (5<<16) = 0x52ea4
# pc = 1b54 + 4 = 1b58 -> r0 = 0x52ea4 + 0x1b58 = 0x549fc
# 1b4c: r6 = 0x4182 + (5<<16) = 0x54182
# pc = 1b56 + 4 = 1b5a -> r6 = 0x54182 + 0x1b5a = 0x55cdc
p_sel1 = read_ptr(0x549fc)
p_cls1 = read_ptr(0x55cdc)
print("Check 1:")
print(f"  class: {read_str(read_ptr(p_cls1 + 16) + 16) if p_cls1 else 'None'}")
print(f"  sel1:  {read_str(p_sel1) if p_sel1 else 'None'}")

# 1b64: r0 = 0x2f0c + (5<<16) = 0x52f0c
# pc = 1b6c + 4 = 1b70 -> r0 = 0x52f0c + 0x1b70 = 0x54a7c
p_sel2 = read_ptr(0x54a7c)
print("Check 2:")
print(f"  sel2:  {read_str(p_sel2) if p_sel2 else 'None'}")

# Check 3:
# 1b7e: r1 = 0x2eea + (5<<16) = 0x52eea
# pc = 1b92 + 4 = 1b96 -> r1 = 0x52eea + 0x1b96 = 0x54a80
# 1b86: r3 = 0x4144 + (5<<16) = 0x54144
# pc = 1b90 + 4 = 1b94 -> r3 = 0x54144 + 0x1b94 = 0x55cd8
p_sel3 = read_ptr(0x54a80)
p_cls3 = read_ptr(0x55cd8)
print("Check 3:")
print(f"  class: {read_str(read_ptr(p_cls3 + 16) + 16) if p_cls3 else 'None'}")
print(f"  sel3:  {read_str(p_sel3) if p_sel3 else 'None'}")
