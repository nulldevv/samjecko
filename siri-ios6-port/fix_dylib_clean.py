import struct
import os

def fix_macho(in_path, out_path):
    with open(in_path, 'rb') as f:
        buf = bytearray(f.read())
    
    file_len = len(buf)
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
    offset = 28
    
    seg_cmds = {}
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
        if cmd == 1: # LC_SEGMENT
            segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
            seg_cmds[segname] = offset
        offset += cmdsize
    
    t_off = seg_cmds['__TEXT']
    d_off = seg_cmds['__DATA']
    l_off = seg_cmds['__LINKEDIT']
    
    t_vm, t_vmsz, t_fo, t_fsz = struct.unpack('<IIII', buf[t_off+24:t_off+40])
    d_vm, d_vmsz, d_fo, d_fsz = struct.unpack('<IIII', buf[d_off+24:d_off+40])
    l_vm, l_vmsz, l_fo, l_fsz = struct.unpack('<IIII', buf[l_off+24:l_off+40])
    
    print(f"\nFixing {os.path.basename(in_path)} (len={file_len}):")
    print(f"  Old __DATA:     vm={hex(d_vm)} fo={hex(d_fo)} fsz={hex(d_fsz)}")
    print(f"  Old __LINKEDIT: vm={hex(l_vm)} fo={hex(l_fo)} fsz={hex(l_fsz)}")
    
    # In the file:
    # __TEXT starts at 0, size is t_fsz (== t_vmsz)
    # __DATA starts at t_fsz, size is d_vmsz
    # __LINKEDIT starts at t_fsz + d_vmsz, size is file_len - (t_fsz + d_vmsz)
    new_d_fo = t_fsz
    new_d_fsz = d_vmsz
    
    new_l_fo = new_d_fo + new_d_fsz
    new_l_fsz = file_len - new_l_fo
    new_l_vmsz = (new_l_fsz + 4095) & ~4095
    
    print(f"  New __DATA:     vm={hex(d_vm)} fo={hex(new_d_fo)} fsz={hex(new_d_fsz)}")
    print(f"  New __LINKEDIT: vm={hex(l_vm)} fo={hex(new_l_fo)} fsz={hex(new_l_fsz)}")
    
    struct.pack_into('<II', buf, d_off + 32, new_d_fo, new_d_fsz)
    struct.pack_into('<IIII', buf, l_off + 24, l_vm, new_l_vmsz, new_l_fo, new_l_fsz)
    
    with open(out_path, 'wb') as f:
        f.write(buf)
    print(f"  Saved to {out_path}")

# Run on AssistantUI
fix_macho('/tmp/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI', '/tmp/AssistantUI.fixed_clean')
