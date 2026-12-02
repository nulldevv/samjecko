import struct
import subprocess

with open('/tmp/Assistant', 'rb') as f:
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
    offset += cmdsize

def vm_to_file(vm):
    for segname, vmaddr, vmsize, fileoff, filesize in segments:
        if vmaddr <= vm < vmaddr + vmsize:
            return fileoff + (vm - vmaddr)
    return None

def file_to_vm(fo):
    for segname, vmaddr, vmsize, fileoff, filesize in segments:
        if fileoff <= fo < fileoff + filesize:
            return vmaddr + (fo - fileoff)
    return None

# Search for selector "supportedAndEnabled"
sel = b'supportedAndEnabled\0'
sel_fo = buf.find(sel)
sel_vm = file_to_vm(sel_fo)
print("sel VM:", hex(sel_vm))

# Find references in method lists
for i in range(0, len(buf)-4, 4):
    if struct.unpack('<I', buf[i:i+4])[0] == sel_vm:
        imp = struct.unpack('<I', buf[i+8:i+12])[0]
        name_p = struct.unpack('<I', buf[i:i+4])[0]
        print(f"Found method in method list at {hex(i)}: imp={hex(imp)}")
        imp_fo = vm_to_file(imp & ~1)
        if imp_fo:
            chunk = buf[imp_fo:imp_fo+0x80]
            with open('/tmp/asst_supp.bin', 'wb') as cf:
                cf.write(chunk)
            out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', '/tmp/asst_supp.bin', '-M', 'force-thumb', f'--adjust-vma={imp & ~1}']).decode()
            print(out)
