with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

import struct
# Read Mach-O header
magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
# Find LC_ID_DYLIB or LC_SEGMENT
offset = 28
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[offset+24:offset+40])
        print(f"Segment {segname}: vm={hex(vmaddr)}, fileoff={hex(fileoff)}")
    offset += cmdsize

# Let's search for "dictation" references in code
# Look for bl / blx to MGGetBoolAnswer or MGCopyAnswer
