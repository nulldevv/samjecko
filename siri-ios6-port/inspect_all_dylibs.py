import struct

for name in ['SAObjects', 'AssistantServices', 'AssistantUI', 'libAWDProtobufSiri.dylib']:
    path = f'/tmp/System/Library/PrivateFrameworks/{name}.framework/{name}' if not name.endswith('.dylib') else f'/tmp/usr/lib/{name}'
    with open(path, 'rb') as f:
        buf = f.read()
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
    offset = 28
    print(f"\n=== {name} ===")
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
        if cmd == 1:
            segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
            vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[offset+24:offset+40])
            print(f"  Seg {segname:<12}: vm={hex(vmaddr):<10} vmsz={hex(vmsize):<10} fileoff={hex(fileoff):<10} filesz={hex(filesize):<10}")
        offset += cmdsize
