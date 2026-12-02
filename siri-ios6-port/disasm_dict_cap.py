import subprocess
import struct

with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28
segments = []
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[offset+24:offset+40])
        segments.append((segname, vmaddr, vmsize, fileoff, filesize))
        print(segname, hex(vmaddr), hex(fileoff))
    elif cmd == 2:
        symoff, nsyms, stroff, strsize = struct.unpack('<IIII', buf[offset+8:offset+24])
    offset += cmdsize

def vm_to_file(vm):
    for segname, vmaddr, vmsize, fileoff, filesize in segments:
        if vmaddr <= vm < vmaddr + vmsize:
            return fileoff + (vm - vmaddr)
    return None

for i in range(nsyms):
    n_strx, n_type, n_sect, n_desc, n_value = struct.unpack('<IBBH I', buf[symoff + i*12 : symoff + (i+1)*12])
    name = buf[stroff + n_strx : buf.find(b'\0', stroff + n_strx)].decode('latin1', 'ignore')
    if name in ['_AFDictationCapable', '_AFDictationRestricted']:
        fo = vm_to_file(n_value & ~1)
        print(f"Found {name} at vm={hex(n_value)}, fo={hex(fo)}")
        chunk = buf[fo:fo+0x40]
        with open(f'/tmp/{name}.bin', 'wb') as df:
            df.write(chunk)
        out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', f'/tmp/{name}.bin', '-M', 'force-thumb', f'--adjust-vma={n_value & ~1}']).decode()
        print(out)
