import struct

with open(r'C:\path\to\siri-ios6-port\AssistantUI.rebased', 'rb') as f:
    buf = f.read()

offset = 28
ncmds = struct.unpack('<I', buf[16:20])[0]
for _ in range(ncmds):
    cmd, cmdsz = struct.unpack('<II', buf[offset:offset+8])
    if cmd in (0xc, 0xd):
        stroff = struct.unpack('<I', buf[offset+8:offset+12])[0]
        s = buf[offset+stroff:offset+cmdsz].split(b'\x00')[0].decode()
        print("AssistantUI links:", s)
    offset += cmdsz
