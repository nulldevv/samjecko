import struct

with open('/tmp/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI', 'rb') as f:
    buf = f.read()

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28

linkedit_fileoff = 0
linkedit_filesize = 0

commands = []
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[offset+24:offset+40])
        print(f"Segment {segname}: fileoff={hex(fileoff)}, filesize={hex(filesize)}, end={hex(fileoff+filesize)}")
        if segname == '__LINKEDIT':
            linkedit_fileoff = fileoff
            linkedit_filesize = filesize
    commands.append((cmd, offset, cmdsize))
    offset += cmdsize

linkedit_end = linkedit_fileoff + linkedit_filesize
print(f"LINKEDIT range: [{hex(linkedit_fileoff)}, {hex(linkedit_end)}]")

for cmd, off, sz in commands:
    body = buf[off+8:off+sz]
    if cmd in [0x22, 0x80000022]: # LC_DYLD_INFO
        rebase_off, rebase_sz, bind_off, bind_sz, weak_off, weak_sz, lazy_off, lazy_sz, exp_off, exp_sz = struct.unpack('<10I', body[:40])
        for name, o, s in [('bind', bind_off, bind_sz), ('lazy', lazy_off, lazy_sz), ('exp', exp_off, exp_sz)]:
            if s > 0:
                print(f"  DYLD_INFO {name}: [{hex(o)}, {hex(o+s)}], in_linkedit: {linkedit_fileoff <= o and o+s <= linkedit_end}")
    elif cmd == 2: # LC_SYMTAB
        symoff, nsyms, stroff, strsize = struct.unpack('<4I', body[:16])
        print(f"  SYMTAB syms: [{hex(symoff)}, {hex(symoff + nsyms*12)}], in_linkedit: {linkedit_fileoff <= symoff and symoff + nsyms*12 <= linkedit_end}")
        print(f"  SYMTAB strings: [{hex(stroff)}, {hex(stroff + strsize)}], in_linkedit: {linkedit_fileoff <= stroff and stroff + strsize <= linkedit_end}")
    elif cmd == 11: # LC_DYSYMTAB
        fields = list(struct.unpack('<18I', body[:72]))
        indoff = fields[12]
        nind = fields[13]
        if nind > 0:
            print(f"  DYSYMTAB indirect: [{hex(indoff)}, {hex(indoff + nind*4)}], in_linkedit: {linkedit_fileoff <= indoff and indoff + nind*4 <= linkedit_end}")
    elif cmd in [0x1d, 0x26, 0x29]: # LC_CODE_SIGNATURE, LC_FUNCTION_STARTS, LC_DATA_IN_CODE
        o, s = struct.unpack('<2I', body[:8])
        cmdname = {0x1d: 'CODE_SIGNATURE', 0x26: 'FUNCTION_STARTS', 0x29: 'DATA_IN_CODE'}[cmd]
        if s > 0:
            print(f"  {cmdname}: [{hex(o)}, {hex(o+s)}], in_linkedit: {linkedit_fileoff <= o and o+s <= linkedit_end}")
