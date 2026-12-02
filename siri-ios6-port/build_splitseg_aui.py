import struct
import mmap
import os

cache_path = r"C:\path\to\siri-ios6-port\dyld_shared_cache_armv7"
target = "/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI"
out_file = r"C:\path\to\siri-ios6-port\AssistantUI.splitseg"

def align_bytes(b, alignment=4):
    rem = len(b) % alignment
    if rem != 0:
        b += b'\x00' * (alignment - rem)
    return b

with open(cache_path, 'rb') as f:
    mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
    hdr = mm[:128]
    mappingOffset, mappingCount, imagesOffset, imagesCount = struct.unpack('<4I', hdr[16:32])
    
    target_addr = None
    for i in range(imagesCount):
        img_info = mm[imagesOffset + i*32 : imagesOffset + (i+1)*32]
        addr, modTime, inode, pathOffset, pad = struct.unpack('<QQQII', img_info)
        end = mm.find(b'\x00', pathOffset)
        p = mm[pathOffset:end].decode('utf-8', errors='ignore')
        if p == target:
            target_addr = addr
            break
            
    assert target_addr is not None
    cache_base = 0x30000000
    file_offset = target_addr - cache_base
    print(f"Found {target} at cache file offset 0x{file_offset:x}")
    
    mh_bytes = mm[file_offset : file_offset + 28]
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<7I', mh_bytes)
    new_flags = flags & ~0x80000000 # clear MH_DYLIB_IN_CACHE
    
    cmd_bytes = mm[file_offset + 28 : file_offset + 28 + sizeofcmds]
    pos = 0
    segments = {}
    dyld_info_cmd = None
    symtab_cmd = None
    dysymtab_cmd = None
    func_starts_cmd = None
    data_in_code_cmd = None
    
    for i in range(ncmds):
        cmd, cmdsize = struct.unpack('<2I', cmd_bytes[pos : pos + 8])
        body = cmd_bytes[pos + 8 : pos + cmdsize]
        if cmd == 0x1: # LC_SEGMENT
            segname = body[:16].split(b'\x00')[0].decode('ascii')
            vmaddr, vmsize, fileoff, filesize, maxprot, initprot, nsects, sflags = struct.unpack('<8I', body[16:48])
            segments[segname] = {
                'lc_pos': pos,
                'vmaddr': vmaddr,
                'vmsize': vmsize,
                'fileoff': fileoff,
                'filesize': filesize,
                'nsects': nsects,
                'sects_pos': pos + 8 + 48
            }
        elif cmd in (0x22, 0x80000022):
            dyld_info_cmd = pos
        elif cmd == 0x2:
            symtab_cmd = pos
        elif cmd == 0xb:
            dysymtab_cmd = pos
        elif cmd == 0x26:
            func_starts_cmd = pos
        elif cmd == 0x29:
            data_in_code_cmd = pos
        pos += cmdsize
        
    text_seg = segments['__TEXT']
    data_seg = segments['__DATA']
    linkedit_seg = segments['__LINKEDIT']
    
    text_fileoff = 0
    text_filesize = text_seg['filesize']
    
    data_fileoff = text_filesize
    data_filesize = data_seg['filesize']
    
    linkedit_fileoff = data_fileoff + data_filesize
    
    text_data = bytearray(mm[file_offset : file_offset + text_filesize])
    data_data = bytearray(mm[data_seg['fileoff'] : data_seg['fileoff'] + data_filesize])
    
    linkedit_data = bytearray()
    
    new_exp_off, new_exp_size = 0, 0
    new_bind_off, new_bind_size = 0, 0
    new_lazy_off, new_lazy_size = 0, 0
    if dyld_info_cmd is not None:
        body = text_data[28 + dyld_info_cmd + 8 : 28 + dyld_info_cmd + 48]
        rebase_off, rebase_sz, bind_off, bind_sz, weak_off, weak_sz, lazy_off, lazy_sz, exp_off, exp_sz = struct.unpack('<10I', body)
        if exp_sz > 0:
            align_bytes(linkedit_data, 4)
            new_exp_off = linkedit_fileoff + len(linkedit_data)
            new_exp_size = exp_sz
            linkedit_data += mm[exp_off : exp_off + exp_sz]
        if bind_sz > 0:
            align_bytes(linkedit_data, 4)
            new_bind_off = linkedit_fileoff + len(linkedit_data)
            new_bind_size = bind_sz
            linkedit_data += mm[bind_off : bind_off + bind_sz]
        if lazy_sz > 0:
            align_bytes(linkedit_data, 4)
            new_lazy_off = linkedit_fileoff + len(linkedit_data)
            new_lazy_size = lazy_sz
            linkedit_data += mm[lazy_off : lazy_off + lazy_sz]
            
    if func_starts_cmd is not None:
        body = text_data[28 + func_starts_cmd + 8 : 28 + func_starts_cmd + 16]
        dataoff, datasize = struct.unpack('<2I', body)
        if datasize > 0:
            align_bytes(linkedit_data, 4)
            new_func_off = linkedit_fileoff + len(linkedit_data)
            new_func_size = datasize
            linkedit_data += mm[dataoff : dataoff + datasize]
            
    if data_in_code_cmd is not None:
        body = text_data[28 + data_in_code_cmd + 8 : 28 + data_in_code_cmd + 16]
        dataoff, datasize = struct.unpack('<2I', body)
        if datasize > 0:
            align_bytes(linkedit_data, 4)
            new_dic_off = linkedit_fileoff + len(linkedit_data)
            new_dic_size = datasize
            linkedit_data += mm[dataoff : dataoff + datasize]
            
    new_ind_off = 0
    if dysymtab_cmd is not None:
        body = text_data[28 + dysymtab_cmd + 8 : 28 + dysymtab_cmd + 80]
        fields = list(struct.unpack('<18I', body))
        indoff = fields[12]
        nind = fields[13]
        if nind > 0:
            align_bytes(linkedit_data, 4)
            new_ind_off = linkedit_fileoff + len(linkedit_data)
            linkedit_data += mm[indoff : indoff + nind * 4]
            
    new_symoff, new_stroff, new_strsize = 0, 0, 0
    if symtab_cmd is not None:
        body = text_data[28 + symtab_cmd + 8 : 28 + symtab_cmd + 24]
        symoff, nsyms, stroff, strsize = struct.unpack('<4I', body)
        align_bytes(linkedit_data, 4)
        new_symoff = linkedit_fileoff + len(linkedit_data)
        linkedit_data += mm[symoff : symoff + nsyms * 12]
        
        max_strx = 0
        for s_idx in range(nsyms):
            s_data = mm[symoff + s_idx*12 : symoff + (s_idx+1)*12]
            n_strx = struct.unpack('<I', s_data[:4])[0]
            if n_strx > max_strx and n_strx < strsize:
                max_strx = n_strx
        end = mm.find(b'\x00', stroff + max_strx)
        needed_strsize = (end - stroff) + 1 if end != -1 else min(strsize, max_strx + 1024)
        align_bytes(linkedit_data, 4)
        new_stroff = linkedit_fileoff + len(linkedit_data)
        new_strsize = needed_strsize
        linkedit_data += mm[stroff : stroff + needed_strsize]
        
    align_bytes(linkedit_data, 4096)
    linkedit_filesize = len(linkedit_data)
    linkedit_vmsize = (linkedit_filesize + 4095) & ~4095
    linkedit_vmaddr = data_seg['vmaddr'] + data_seg['vmsize']
    
    # Patch Mach-O headers
    # Flags
    struct.pack_into('<I', text_data, 24, new_flags)
    
    # __TEXT segment: keep vmaddr (0x33cdd000), set fileoff=0, filesize=text_filesize
    t_lc = 28 + text_seg['lc_pos']
    struct.pack_into('<II', text_data, t_lc + 32, text_fileoff, text_filesize)
    for s_idx in range(text_seg['nsects']):
        s_off_pos = 28 + text_seg['sects_pos'] + s_idx * 68 + 32
        saddr = struct.unpack('<I', text_data[s_off_pos : s_off_pos + 4])[0]
        new_soff = text_fileoff + (saddr - text_seg['vmaddr'])
        struct.pack_into('<I', text_data, s_off_pos + 8, new_soff)
        
    # __DATA segment: keep vmaddr (0x39e76000), set fileoff=data_fileoff, filesize=data_filesize
    d_lc = 28 + data_seg['lc_pos']
    struct.pack_into('<II', text_data, d_lc + 32, data_fileoff, data_filesize)
    for s_idx in range(data_seg['nsects']):
        s_off_pos = 28 + data_seg['sects_pos'] + s_idx * 68 + 32
        saddr = struct.unpack('<I', text_data[s_off_pos : s_off_pos + 4])[0]
        new_soff = data_fileoff + (saddr - data_seg['vmaddr'])
        struct.pack_into('<I', text_data, s_off_pos + 8, new_soff)
        
    # __LINKEDIT segment: vmaddr=linkedit_vmaddr, vmsize=linkedit_vmsize, fileoff=linkedit_fileoff, filesize=linkedit_filesize
    l_lc = 28 + linkedit_seg['lc_pos']
    struct.pack_into('<IIII', text_data, l_lc + 24, linkedit_vmaddr, linkedit_vmsize, linkedit_fileoff, linkedit_filesize)
    
    if dyld_info_cmd is not None:
        info_lc = 28 + dyld_info_cmd + 8
        struct.pack_into('<10I', text_data, info_lc,
                         0, 0,
                         new_bind_off, new_bind_size,
                         0, 0,
                         new_lazy_off, new_lazy_size,
                         new_exp_off, new_exp_size)
    if symtab_cmd is not None:
        sym_lc = 28 + symtab_cmd + 8
        struct.pack_into('<4I', text_data, sym_lc, new_symoff, nsyms, new_stroff, new_strsize)
    if dysymtab_cmd is not None:
        dysym_lc = 28 + dysymtab_cmd + 8
        fields[12] = new_ind_off
        fields[14] = 0
        fields[15] = 0
        fields[16] = 0
        fields[17] = 0
        struct.pack_into('<18I', text_data, dysym_lc, *fields)
    if func_starts_cmd is not None:
        func_lc = 28 + func_starts_cmd + 8
        struct.pack_into('<2I', text_data, func_lc, new_func_off, new_func_size)
    if data_in_code_cmd is not None:
        dic_lc = 28 + data_in_code_cmd + 8
        struct.pack_into('<2I', text_data, dic_lc, new_dic_off, new_dic_size)

    final_data = text_data + data_data + linkedit_data
    with open(out_file, 'wb') as f:
        f.write(final_data)
    print(f"Saved {len(final_data)} bytes to {out_file}!")
