with open('/tmp/Assistant', 'rb') as f:
    buf = f.read()

import struct

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28
bind_off = 0
bind_size = 0
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd in [0x22, 0x80000022]:
        rebase_off, rebase_size, bind_off, bind_size, weak_bind_off, weak_bind_size, lazy_bind_off, lazy_bind_size, export_off, export_size = struct.unpack('<10I', buf[offset+8:offset+48])
    offset += cmdsize

# Print all strings in bind_off
import re
for m in re.finditer(b'_OBJC_CLASS_\\$_[A-Za-z0-9_]+', buf[bind_off:bind_off+bind_size]):
    print(m.group(0).decode())
