with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct

def vm_to_file(vm):
    if 0x1000 <= vm < 0x214000:
        return vm - 0x1000
    if 0x214000 <= vm < 0x271000:
        return 0x213000 + (vm - 0x214000)
    return None

def file_to_vm(fo):
    if fo < 0x213000:
        return fo + 0x1000
    return fo - 0x213000 + 0x214000

def read_str(vm):
    fo = vm_to_file(vm)
    if fo is not None:
        end = buf.find(b'\0', fo)
        return buf[fo:end].decode('latin1', 'ignore')
    return ''

# Let's search who implements 0x187fa5
target = 0x187fa5
for fo in range(0, len(buf)-4, 4):
    if struct.unpack('<I', buf[fo:fo+4])[0] == target:
        name_p = struct.unpack('<I', buf[fo-8:fo-4])[0]
        types_p = struct.unpack('<I', buf[fo-4:fo])[0]
        print(f"Method entry at fileoff {hex(fo-8)}: {read_str(name_p)} {read_str(types_p)} -> {hex(target)}")
        
        # Now find the method list header before fo-8
        # Scan backward for entsize (12)
        for h in range(fo-8-8, max(0, fo-8-500), -4):
            entsize, count = struct.unpack('<II', buf[h:h+8])
            if (entsize & 0xffff) == 12 and count < 1000:
                # check if fo-8 falls inside this list
                if h + 8 <= fo-8 < h + 8 + count * 12:
                    ml_vm = file_to_vm(h)
                    print(f"  Belongs to method_list at vm {hex(ml_vm)} (count={count})")
                    # Search who references ml_vm
                    for r in range(0, len(buf)-4, 4):
                        if struct.unpack('<I', buf[r:r+4])[0] == ml_vm:
                            ro_vm = file_to_vm(r - 20) # if baseMethods
                            name_p = struct.unpack('<I', buf[r-4:r])[0]
                            print(f"    Referenced by class_ro at {hex(ro_vm)}: class name='{read_str(name_p)}'")
                    break
