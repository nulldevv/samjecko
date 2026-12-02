import struct
import os

def fix_dylib(path):
    with open(path, 'rb') as f:
        buf = bytearray(f.read())
    
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
    offset = 28
    
    seg_cmds = []
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
        if cmd == 1: # LC_SEGMENT
            segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
            seg_cmds.append((segname, offset))
        offset += cmdsize
    
    text_off = None
    data_off = None
    linkedit_off = None
    
    for segname, off in seg_cmds:
        if segname == '__TEXT': text_off = off
        elif segname == '__DATA': data_off = off
        elif segname == '__LINKEDIT': linkedit_off = off
        
    t_vm, t_vmsz, t_fo, t_fsz = struct.unpack('<IIII', buf[text_off+24:text_off+40])
    d_vm, d_vmsz, d_fo, d_fsz = struct.unpack('<IIII', buf[data_off+24:data_off+40])
    l_vm, l_vmsz, l_fo, l_fsz = struct.unpack('<IIII', buf[linkedit_off+24:linkedit_off+40])
    
    print(f"\nBefore {os.path.basename(path)} (len={len(buf)}):")
    print(f"  __TEXT:     vm={hex(t_vm)} vmsz={hex(t_vmsz)} fo={hex(t_fo)} fsz={hex(t_fsz)}")
    print(f"  __DATA:     vm={hex(d_vm)} vmsz={hex(d_vmsz)} fo={hex(d_fo)} fsz={hex(d_fsz)}")
    print(f"  __LINKEDIT: vm={hex(l_vm)} vmsz={hex(l_vmsz)} fo={hex(l_fo)} fsz={hex(l_fsz)}")
    
    new_t_fo = 0
    new_t_fsz = t_vmsz
    
    new_d_fo = new_t_fsz
    new_d_fsz = d_vmsz
    
    new_l_fo = new_d_fo + new_d_fsz
    new_l_fsz = len(buf) - new_l_fo
    new_l_vmsz = (new_l_fsz + 4095) & ~4095
    
    print(f"After {os.path.basename(path)}:")
    print(f"  __TEXT:     vm={hex(t_vm)} vmsz={hex(t_vmsz)} fo={hex(new_t_fo)} fsz={hex(new_t_fsz)}")
    print(f"  __DATA:     vm={hex(d_vm)} vmsz={hex(d_vmsz)} fo={hex(new_d_fo)} fsz={hex(new_d_fsz)}")
    print(f"  __LINKEDIT: vm={hex(l_vm)} vmsz={hex(new_l_vmsz)} fo={hex(new_l_fo)} fsz={hex(new_l_fsz)}")
    
    struct.pack_into('<II', buf, text_off + 32, new_t_fo, new_t_fsz)
    struct.pack_into('<II', buf, data_off + 32, new_d_fo, new_d_fsz)
    struct.pack_into('<IIII', buf, linkedit_off + 24, l_vm, new_l_vmsz, new_l_fo, new_l_fsz)
    
    # Also update section offsets in __DATA
    d_nsects = struct.unpack('<I', buf[data_off+48:data_off+52])[0]
    for s_idx in range(d_nsects):
        s_off = data_off + 56 + s_idx * 68
        s_addr = struct.unpack('<I', buf[s_off+32:s_off+36])[0]
        new_soff = new_d_fo + (s_addr - d_vm)
        struct.pack_into('<I', buf, s_off + 40, new_soff)
        
    out_path = path + '.fixed'
    with open(out_path, 'wb') as f:
        f.write(buf)
    print(f"Saved {out_path}")

for name in ['SAObjects', 'AssistantServices', 'AssistantUI', 'libAWDProtobufSiri.dylib']:
    p = f'/tmp/System/Library/PrivateFrameworks/{name}.framework/{name}' if not name.endswith('.dylib') else f'/tmp/usr/lib/{name}'
    fix_dylib(p)
