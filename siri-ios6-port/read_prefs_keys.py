import struct

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
segments = []
offset = 28
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[offset+24:offset+40])
        segments.append((segname, vmaddr, vmsize, fileoff, filesize))
        print(f"Segment {segname}: vm={hex(vmaddr)} size={hex(vmsize)} fileoff={hex(fileoff)} filesize={hex(filesize)}")
    offset += cmdsize

def vm_to_file(vm):
    for segname, vmaddr, vmsize, fileoff, filesize in segments:
        if vmaddr <= vm < vmaddr + vmsize:
            return fileoff + (vm - vmaddr)
    return None

def read_str(vm):
    fo = vm_to_file(vm)
    if fo is not None and fo < len(buf):
        end = buf.find(b'\0', fo)
        return buf[fo:end].decode('latin1', 'ignore')
    return ''

def read_ptr(vm):
    fo = vm_to_file(vm)
    if fo is not None and fo + 4 <= len(buf):
        return struct.unpack('<I', buf[fo:fo+4])[0]
    return None

for vm in [0x260a8c, 0x260a6c]:
    fo = vm_to_file(vm)
    p = read_ptr(vm)
    print(f"VM {hex(vm)} (fileoff={hex(fo) if fo is not None else 'None'}): ptr={hex(p) if p is not None else 'None'}")
    if p:
        print(f"   String at ptr: '{read_str(p)}'")
    if fo is not None and fo + 16 <= len(buf):
        raw = buf[fo:fo+16]
        print(f"   Raw bytes: {raw.hex()}")
        isa, info, data_p, length = struct.unpack('<IIII', raw)
        print(f"   CFString? data_ptr={hex(data_p)}, length={length}, str='{read_str(data_p)}'")
