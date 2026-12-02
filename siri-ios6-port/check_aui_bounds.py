from __future__ import with_statement
import struct

with open('/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI', 'rb') as f:
    buf = f.read()

print "File length:", len(buf), hex(len(buf))
magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28

linkedit_fo = 0
linkedit_fs = 0

commands = []
for i in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1: # LC_SEGMENT
        segname = buf[offset+8:offset+24].split('\0')[0]
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[offset+24:offset+40])
        print "SEGMENT: %-12s vm=%x..%x file=%x..%x" % (segname, vmaddr, vmaddr+vmsize, fileoff, fileoff+filesize)
        if segname == '__LINKEDIT':
            linkedit_fo = fileoff
            linkedit_fs = filesize
    elif cmd in (0x2, 0xb, 0x22, 0x80000022): # LC_SYMTAB, LC_DYSYMTAB, LC_DYLD_INFO
        commands.append((cmd, offset, cmdsize))
    offset += cmdsize

print "\nLINKEDIT spans fileoff: 0x%x .. 0x%x" % (linkedit_fo, linkedit_fo + linkedit_fs)

for cmd, off, cmdsize in commands:
    if cmd == 0x2: # LC_SYMTAB
        symoff, nsyms, stroff, strsize = struct.unpack('<IIII', buf[off+8:off+24])
        print "LC_SYMTAB: symoff=%x..%x stroff=%x..%x" % (symoff, symoff + nsyms*12, stroff, stroff + strsize)
        if symoff < linkedit_fo or (symoff + nsyms*12) > (linkedit_fo + linkedit_fs):
            print "  --> OUT OF LINKEDIT BOUNDS!"
        if stroff < linkedit_fo or (stroff + strsize) > (linkedit_fo + linkedit_fs):
            print "  --> OUT OF LINKEDIT BOUNDS!"
    elif cmd == 0xb: # LC_DYSYMTAB
        print "LC_DYSYMTAB..."
        # dysymtab has indirectsymoff, extreloff, locreloff
        # unpack dysymtab fields:
        dysym = struct.unpack('<18I', buf[off+8:off+80])
        # indirectsymoff is at off + 56
        ind_off, ind_cnt = dysym[12], dysym[13]
        print "  indirectsym: off=%x, cnt=%d (%x..%x)" % (ind_off, ind_cnt, ind_off, ind_off + ind_cnt*4)
        if ind_cnt > 0 and (ind_off < linkedit_fo or (ind_off + ind_cnt*4) > (linkedit_fo + linkedit_fs)):
            print "  --> IND_SYM OUT OF LINKEDIT BOUNDS!"
    elif cmd in (0x22, 0x80000022): # LC_DYLD_INFO
        rebase_off, rebase_sz, bind_off, bind_sz, weak_off, weak_sz, lazy_off, lazy_sz, exp_off, exp_sz = struct.unpack('<10I', buf[off+8:off+48])
        print "LC_DYLD_INFO:"
        for name, o, s in [('rebase', rebase_off, rebase_sz), ('bind', bind_off, bind_sz),
                           ('weak', weak_off, weak_sz), ('lazy', lazy_off, lazy_sz), ('export', exp_off, exp_sz)]:
            print "  %-8s off=%x..%x" % (name, o, o+s)
            if s > 0 and (o < linkedit_fo or (o + s) > (linkedit_fo + linkedit_fs)):
                print "  --> %s OUT OF LINKEDIT BOUNDS!" % name
