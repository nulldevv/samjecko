import struct
import os
import mmap

def align(val, alignment=4):
    rem = val % alignment
    if rem != 0:
        return val + (alignment - rem)
    return val

def align_bytes(b, alignment=4):
    rem = len(b) % alignment
    if rem != 0:
        b += b'\x00' * (alignment - rem)
    return b

def extract_dylib(mm, target_path, out_file):
    print(f"Extracting {target_path}...", flush=True)
    hdr = mm[:128]
    mappingOffset, mappingCount, imagesOffset, imagesCount = struct.unpack('<4I', hdr[16:32])
    
    # 1. Find the target image
    target_addr = None
    for i in range(imagesCount):
        img_info = mm[imagesOffset + i*32 : imagesOffset + (i+1)*32]
        addr, modTime, inode, pathOffset, pad = struct.unpack('<QQQII', img_info)
        end = mm.find(b'\x00', pathOffset)
        p = mm[pathOffset:end].decode('utf-8', errors='ignore')
        if p == target_path:
            target_addr = addr
            break
            
    if target_addr is None:
        raise ValueError(f"Image {target_path} not found in cache!")
        
    cache_base = 0x30000000
    file_offset = target_addr - cache_base
    print(f"  Found at addr 0x{target_addr:x}, cache file offset 0x{file_offset:x}", flush=True)
    
    # 2. Parse Mach-O header
    mh_bytes = mm[file_offset : file_offset + 28]
    magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<7I', mh_bytes)
    assert magic == 0xfeedface, f"Invalid Mach-O magic: 0x{magic:x}"
    
    # Remove MH_DYLIB_IN_CACHE flag (0x80000000)
    new_flags = flags & ~0x80000000
    
    # Read all load commands
    cmd_bytes = mm[file_offset + 28 : file_offset + 28 + sizeofcmds]
    
    segments = {}
    pos = 0
    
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
        elif cmd in (0x22, 0x80000022): # LC_DYLD_INFO / LC_DYLD_INFO_ONLY
            dyld_info_cmd = pos
        elif cmd == 0x2: # LC_SYMTAB
            symtab_cmd = pos
        elif cmd == 0xb: # LC_DYSYMTAB
            dysymtab_cmd = pos
        elif cmd == 0x26: # LC_FUNCTION_STARTS
            func_starts_cmd = pos
        elif cmd == 0x29: # LC_DATA_IN_CODE
            data_in_code_cmd = pos
            
        pos += cmdsize
        
    print(f"  Segments: {list(segments.keys())}", flush=True)
    
    text_seg = segments['__TEXT']
    data_seg = segments['__DATA']
    linkedit_seg = segments['__LINKEDIT']
    
    text_fileoff = 0
    text_filesize = text_seg['filesize']
    
    data_fileoff = text_filesize
    data_filesize = data_seg['filesize']
    
    linkedit_fileoff = data_fileoff + data_filesize
    
    text_cache_off = file_offset
    data_cache_off = data_seg['fileoff']
    
    text_data = bytearray(mm[text_cache_off : text_cache_off + text_filesize])
    data_data = bytearray(mm[data_cache_off : data_cache_off + data_filesize])
    
    linkedit_data = bytearray()
    
    # 1. Export trie, bind, lazy_bind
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

    # 2. Function starts
    new_func_off, new_func_size = 0, 0
    if func_starts_cmd is not None:
        body = text_data[28 + func_starts_cmd + 8 : 28 + func_starts_cmd + 16]
        dataoff, datasize = struct.unpack('<2I', body)
        if datasize > 0:
            align_bytes(linkedit_data, 4)
            new_func_off = linkedit_fileoff + len(linkedit_data)
            new_func_size = datasize
            linkedit_data += mm[dataoff : dataoff + datasize]
            
    # 3. Data in code
    new_dic_off, new_dic_size = 0, 0
    if data_in_code_cmd is not None:
        body = text_data[28 + data_in_code_cmd + 8 : 28 + data_in_code_cmd + 16]
        dataoff, datasize = struct.unpack('<2I', body)
        if datasize > 0:
            align_bytes(linkedit_data, 4)
            new_dic_off = linkedit_fileoff + len(linkedit_data)
            new_dic_size = datasize
            linkedit_data += mm[dataoff : dataoff + datasize]

    # 4. Indirect symbols
    new_ind_off = 0
    nind = 0
    if dysymtab_cmd is not None:
        body = text_data[28 + dysymtab_cmd + 8 : 28 + dysymtab_cmd + 80]
        fields = list(struct.unpack('<18I', body))
        indoff = fields[12]
        nind = fields[13]
        if nind > 0:
            align_bytes(linkedit_data, 4)
            new_ind_off = linkedit_fileoff + len(linkedit_data)
            linkedit_data += mm[indoff : indoff + nind * 4]

    # 5. Symbols and string pool
    new_symoff, new_stroff, new_strsize = 0, 0, 0
    if symtab_cmd is not None:
        body = text_data[28 + symtab_cmd + 8 : 28 + symtab_cmd + 24]
        symoff, nsyms, stroff, strsize = struct.unpack('<4I', body)
        
        # Copy symbol table
        align_bytes(linkedit_data, 4)
        new_symoff = linkedit_fileoff + len(linkedit_data)
        linkedit_data += mm[symoff : symoff + nsyms * 12]
        
        # Find max string offset referenced by symbols
        max_strx = 0
        for s_idx in range(nsyms):
            s_data = mm[symoff + s_idx*12 : symoff + (s_idx+1)*12]
            n_strx = struct.unpack('<I', s_data[:4])[0]
            if n_strx > max_strx and n_strx < strsize:
                max_strx = n_strx
                
        # Find string end of max_strx
        end = mm.find(b'\x00', stroff + max_strx)
        if end != -1:
            needed_strsize = (end - stroff) + 1
        else:
            needed_strsize = min(strsize, max_strx + 1024)
            
        align_bytes(linkedit_data, 4)
        new_stroff = linkedit_fileoff + len(linkedit_data)
        new_strsize = needed_strsize
        linkedit_data += mm[stroff : stroff + needed_strsize]

    # Pad linkedit to 4096 boundary
    align_bytes(linkedit_data, 4096)
    linkedit_filesize = len(linkedit_data)
    linkedit_vmsize = len(linkedit_data)
    
    # 3. Patch load commands in text_data
    # 3a. Mach-O header flags
    struct.pack_into('<I', text_data, 24, new_flags)
    
    # 3b. __TEXT segment & sections
    t_lc = 28 + text_seg['lc_pos']
    struct.pack_into('<II', text_data, t_lc + 24, text_fileoff, text_filesize)
    for s_idx in range(text_seg['nsects']):
        s_off_pos = 28 + text_seg['sects_pos'] + s_idx * 68 + 32
        saddr = struct.unpack('<I', text_data[s_off_pos : s_off_pos + 4])[0]
        new_soff = text_fileoff + (saddr - text_seg['vmaddr'])
        struct.pack_into('<I', text_data, s_off_pos + 8, new_soff)
        
    # 3c. __DATA segment & sections
    d_lc = 28 + data_seg['lc_pos']
    struct.pack_into('<II', text_data, d_lc + 24, data_fileoff, data_filesize)
    for s_idx in range(data_seg['nsects']):
        s_off_pos = 28 + data_seg['sects_pos'] + s_idx * 68 + 32
        saddr = struct.unpack('<I', text_data[s_off_pos : s_off_pos + 4])[0]
        new_soff = data_fileoff + (saddr - data_seg['vmaddr'])
        struct.pack_into('<I', text_data, s_off_pos + 8, new_soff)
        
    # 3d. __LINKEDIT segment
    l_lc = 28 + linkedit_seg['lc_pos']
    struct.pack_into('<IIII', text_data, l_lc + 20, linkedit_vmsize, linkedit_fileoff, linkedit_filesize, 1) # maxprot/initprot
    
    # 3e. LC_DYLD_INFO_ONLY
    if dyld_info_cmd is not None:
        info_lc = 28 + dyld_info_cmd + 8
        struct.pack_into('<10I', text_data, info_lc,
                         0, 0, # rebase
                         new_bind_off, new_bind_size,
                         0, 0, # weak_bind
                         new_lazy_off, new_lazy_size,
                         new_exp_off, new_exp_size)
                         
    # 3f. LC_SYMTAB
    if symtab_cmd is not None:
        sym_lc = 28 + symtab_cmd + 8
        struct.pack_into('<4I', text_data, sym_lc, new_symoff, nsyms, new_stroff, new_strsize)
        
    # 3g. LC_DYSYMTAB
    if dysymtab_cmd is not None:
        dysym_lc = 28 + dysymtab_cmd + 8
        fields[12] = new_ind_off
        fields[14] = 0 # extreloff
        fields[15] = 0 # nextrel
        fields[16] = 0 # locreloff
        fields[17] = 0 # nlocrel
        struct.pack_into('<18I', text_data, dysym_lc, *fields)
        
    # 3h. LC_FUNCTION_STARTS
    if func_starts_cmd is not None:
        func_lc = 28 + func_starts_cmd + 8
        struct.pack_into('<2I', text_data, func_lc, new_func_off, new_func_size)
        
    # 3i. LC_DATA_IN_CODE
    if data_in_code_cmd is not None:
        dic_lc = 28 + data_in_code_cmd + 8
        struct.pack_into('<2I', text_data, dic_lc, new_dic_off, new_dic_size)

    final_data = text_data + data_data + linkedit_data
    os.makedirs(os.path.dirname(out_file), exist_ok=True)
    with open(out_file, 'wb') as f:
        f.write(final_data)
        
    print(f"  Successfully extracted {len(final_data)} bytes -> {out_file}", flush=True)

if __name__ == '__main__':
    cache_path = r"C:\path\to\siri-ios6-port\dyld_shared_cache_armv7"
    with open(cache_path, 'rb') as f:
        with mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as mm:
            extracts = [
                ("/System/Library/PrivateFrameworks/SAObjects.framework/SAObjects",
                 r"C:\path\to\siri-ios6-port\extracted\System\Library\PrivateFrameworks\SAObjects.framework\SAObjects"),
                ("/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices",
                 r"C:\path\to\siri-ios6-port\extracted\System\Library\PrivateFrameworks\AssistantServices.framework\AssistantServices"),
                ("/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI",
                 r"C:\path\to\siri-ios6-port\extracted\System\Library\PrivateFrameworks\AssistantUI.framework\AssistantUI"),
                ("/usr/lib/libAWDProtobufSiri.dylib",
                 r"C:\path\to\siri-ios6-port\extracted\usr\lib\libAWDProtobufSiri.dylib"),
            ]
            
            for target, out_p in extracts:
                extract_dylib(mm, target, out_p)
    print("ALL EXTRACTIONS COMPLETED SUCCESSFULLY!", flush=True)
