import struct

with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

cmd_off = 28
ncmds = struct.unpack('<I', buf[16:20])[0]
base_vm = None
for _ in range(ncmds):
    cmd, cmdsz = struct.unpack('<II', buf[cmd_off:cmd_off+8])
    if cmd == 1:
        segname = buf[cmd_off+8:cmd_off+24].split(b'\x00')[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[cmd_off+24:cmd_off+40])
        print(segname, hex(vmaddr), hex(vmsize), hex(fileoff), hex(filesize))
        if segname == '__TEXT':
            base_vm = vmaddr
    cmd_off += cmdsz

sel1 = b"setDictationIsEnabled:\0"
sel2 = b"dictationIsEnabled\0"
p1 = buf.find(sel1)
p2 = buf.find(sel2)
print("sel1:", hex(p1), "sel2:", hex(p2))

# In Mach-O, if string is at fileoff p, its vmaddr is base_vm + p
vm1 = base_vm + p1
vm2 = base_vm + p2
print("vm1:", hex(vm1), "vm2:", hex(vm2))

def find_ptrs(val):
    needle = struct.pack('<I', val)
    idx = 0
    res = []
    while True:
        idx = buf.find(needle, idx)
        if idx == -1: break
        res.append(idx)
        idx += 4
    return res

print("Refs to vm1 (setDictationIsEnabled:):", [hex(x) for x in find_ptrs(vm1)])
print("Refs to vm2 (dictationIsEnabled):", [hex(x) for x in find_ptrs(vm2)])

for r in find_ptrs(vm2):
    # r is method_name in method_t
    # method_t: SEL name (4), const char* types (4), IMP imp (4)
    types_ptr = struct.unpack('<I', buf[r+4:r+8])[0]
    imp_ptr = struct.unpack('<I', buf[r+8:r+12])[0]
    print(f"Method at {hex(r)}: types={hex(types_ptr)}, imp={hex(imp_ptr)}")
