import struct
import mmap

cache_path = r"C:\path\to\siri-ios6-port\dyld_shared_cache_armv7"
target = "/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI"

with open(cache_path, 'rb') as f:
    mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
    hdr = mm[:128]
    mappingOffset, mappingCount, imagesOffset, imagesCount = struct.unpack('<4I', hdr[16:32])
    print(f"imagesCount: {imagesCount}")
    
    for i in range(imagesCount):
        img_info = mm[imagesOffset + i*32 : imagesOffset + (i+1)*32]
        addr, modTime, inode, pathOffset, pad = struct.unpack('<QQQII', img_info)
        end = mm.find(b'\x00', pathOffset)
        p = mm[pathOffset:end].decode('utf-8', errors='ignore')
        if p == target:
            print(f"Found {target} at addr 0x{addr:x}")
            cache_base = 0x30000000
            file_offset = addr - cache_base
            mh = mm[file_offset : file_offset + 28]
            magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<7I', mh)
            print(f"ncmds: {ncmds}, flags: 0x{flags:x}")
            
            cmd_bytes = mm[file_offset + 28 : file_offset + 28 + sizeofcmds]
            pos = 0
            for _ in range(ncmds):
                cmd, cmdsz = struct.unpack('<2I', cmd_bytes[pos : pos + 8])
                if cmd == 1:
                    body = cmd_bytes[pos + 8 : pos + cmdsz]
                    segname = body[:16].split(b'\x00')[0].decode('ascii')
                    vmaddr, vmsize, fileoff, filesize, maxprot, initprot, nsects, sflags = struct.unpack('<8I', body[16:48])
                    print(f"Seg {segname:<12}: vm={hex(vmaddr)} vmsz={hex(vmsize)} fileoff={hex(fileoff)} fsz={hex(filesize)} nsects={nsects}")
                    soff = 48
                    for _ in range(nsects):
                        s_body = body[soff : soff + 68]
                        sname = s_body[:16].split(b'\x00')[0].decode('ascii')
                        s_addr, s_size, s_fo = struct.unpack('<3I', s_body[32:44])
                        print(f"    Sect {sname:<18}: addr={hex(s_addr)} sz={hex(s_size)} fo={hex(s_fo)}")
                        soff += 68
                elif cmd in (0x22, 0x80000022):
                    body = cmd_bytes[pos + 8 : pos + cmdsz]
                    rebase_off, rebase_sz, bind_off, bind_sz, weak_off, weak_sz, lazy_off, lazy_sz, exp_off, exp_sz = struct.unpack('<10I', body)
                    print(f"LC_DYLD_INFO: rebase={hex(rebase_off)} sz={hex(rebase_sz)}, bind={hex(bind_off)} sz={hex(bind_sz)}, lazy={hex(lazy_off)} sz={hex(lazy_sz)}, exp={hex(exp_off)} sz={hex(exp_sz)}")
                elif cmd == 2:
                    body = cmd_bytes[pos + 8 : pos + cmdsz]
                    symoff, nsyms, stroff, strsize = struct.unpack('<4I', body)
                    print(f"LC_SYMTAB: symoff={hex(symoff)} nsyms={nsyms} stroff={hex(stroff)} strsize={hex(strsize)}")
                pos += cmdsz
            break
