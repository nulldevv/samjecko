import struct
import mmap
import os

cache_path = r"C:\path\to\siri-ios6-port\dyld_shared_cache_armv7"
target = "/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI"
out_file = r"C:\path\to\siri-ios6-port\AssistantUI.rebased"

def uleb128(val):
    res = bytearray()
    while True:
        byte = val & 0x7F
        val >>= 7
        if val != 0:
            byte |= 0x80
        res.append(byte)
        if val == 0:
            break
    return res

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
    # Clear MH_DYLIB_IN_CACHE (0x80000000) and clear MH_SPLIT_SEGS (0x20)
    new_flags = (flags & ~0x80000000) & ~0x20
    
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
    
    orig_text_vm = text_seg['vmaddr'] # 0x33cdd000
    orig_data_vm = data_seg['vmaddr'] # 0x39e76000
    
    new_text_vm = 0
    new_text_fo = 0
    new_text_fsz = text_seg['filesize'] # 0x15000
    new_text_vmsz = text_seg['vmsize']
    
    new_data_vm = new_text_fsz # 0x15000
    new_data_fo = new_text_fsz
    new_data_fsz = data_seg['filesize'] # 0x4000
    new_data_vmsz = data_seg['vmsize']
    
    new_linkedit_vm = new_data_vm + new_data_vmsz # 0x19000
    new_linkedit_fo = new_data_fo + new_data_fsz # 0x19000
    
    text_data = bytearray(mm[file_offset : file_offset + new_text_fsz])
    data_data = bytearray(mm[data_seg['fileoff'] : data_seg['fileoff'] + new_data_fsz])
    
    # Rebase internal pointers in data_data
    rebase_offsets = []
    for off in range(0, len(data_data), 4):
        val = struct.unpack('<I', data_data[off : off + 4])[0]
        if orig_text_vm <= val < orig_text_vm + new_text_vmsz:
            new_val = (val - orig_text_vm) + new_text_vm
            struct.pack_into('<I', data_data, off, new_val)
            rebase_offsets.append(off)
        elif orig_data_vm <= val < orig_data_vm + new_data_vmsz:
            new_val = (val - orig_data_vm) + new_data_vm
            struct.pack_into('<I', data_data, off, new_val)
            rebase_offsets.append(off)
            
    print(f"Rebased {len(rebase_offsets)} pointers in __DATA!")
    
    # Generate dyld rebase stream
    # REBASE_OPCODE_SET_TYPE_IMM(1) = 0x11
    # For each offset in __DATA (segment index 1):
    # REBASE_OPCODE_SET_SEGMENT_AND_OFFSET_ULEB(1) = 0x21 + uleb128(offset)
    # REBASE_OPCODE_DO_REBASE_IMM_TIMES(1) = 0x51
    # End with REBASE_OPCODE_DONE = 0x00
    rebase_stream = bytearray()
    rebase_stream.append(0x11) # SET_TYPE_IMM(REBASE_TYPE_POINTER)
    
    # We can optimize sequential runs or output opcodes
    last_seg = -1
    cur_addr = 0
    for off in rebase_offsets:
        rebase_stream.append(0x21) # SET_SEGMENT_AND_OFFSET_ULEB for segment 1 (__DATA)
        rebase_stream += uleb128(off)
        rebase_stream.append(0x51) # DO_REBASE_IMM_TIMES(1)
    rebase_stream.append(0x00) # DONE
    
    align_bytes(rebase_stream, 4)
    print(f"Rebase stream size: {len(rebase_stream)} bytes")
    
    linkedit_data = bytearray()
    
    # 1. Rebase info
    new_rebase_off = new_linkedit_fo + len(linkedit_data)
    new_rebase_sz = len(rebase_stream)
    linkedit_data += rebase_stream
    
    # 2. Bind, lazy_bind, export
    new_exp_off, new_exp_size = 0, 0
    new_bind_off, new_bind_size = 0, 0
    new_lazy_off, new_lazy_size = 0, 0
    if dyld_info_cmd is not None:
        body = text_data[28 + dyld_info_cmd + 8 : 28 + dyld_info_cmd + 48]
        rebase_off, rebase_sz, bind_off, bind_sz, weak_off, weak_sz, lazy_off, lazy_sz, exp_off, exp_sz = struct.unpack('<10I', body)
        if exp_sz > 0:
            align_bytes(linkedit_data, 4)
            new_exp_off = new_linkedit_fo + len(linkedit_data)
            new_exp_size = exp_sz
            linkedit_data += mm[exp_off : exp_off + exp_sz]
        if bind_sz > 0:
            align_bytes(linkedit_data, 4)
            new_bind_off = new_linkedit_fo + len(linkedit_data)
            new_bind_size = bind_sz
            linkedit_data += mm[bind_off : bind_off + bind_sz]
        if lazy_sz > 0:
            align_bytes(linkedit_data, 4)
            new_lazy_off = new_linkedit_fo + len(linkedit_data)
            new_lazy_size = lazy_sz
            linkedit_data += mm[lazy_off : lazy_off + lazy_sz]
            
    # 3. Func starts
    new_func_off, new_func_size = 0, 0
    if func_starts_cmd is not None:
        body = text_data[28 + func_starts_cmd + 8 : 28 + func_starts_cmd + 16]
        dataoff, datasize = struct.unpack('<2I', body)
        if datasize > 0:
            align_bytes(linkedit_data, 4)
            new_func_off = new_linkedit_fo + len(linkedit_data)
            new_func_size = datasize
            linkedit_data += mm[dataoff : dataoff + datasize]
            
    # 4. Data in code
    new_dic_off, new_dic_size = 0, 0
    if data_in_code_cmd is not None:
        body = text_data[28 + data_in_code_cmd + 8 : 28 + data_in_code_cmd + 16]
        dataoff, datasize = struct.unpack('<2I', body)
        if datasize > 0:
            align_bytes(linkedit_data, 4)
            new_dic_off = new_linkedit_fo + len(linkedit_data)
            new_dic_size = datasize
            linkedit_data += mm[dataoff : dataoff + datasize]
            
    # 5. Indirect symbols
    new_ind_off = 0
    if dysymtab_cmd is not None:
        body = text_data[28 + dysymtab_cmd + 8 : 28 + dysymtab_cmd + 80]
        fields = list(struct.unpack('<18I', body))
        indoff = fields[12]
        nind = fields[13]
        if nind > 0:
            align_bytes(linkedit_data, 4)
            new_ind_off = new_linkedit_fo + len(linkedit_data)
            linkedit_data += mm[indoff : indoff + nind * 4]
            
    # 6. Symtab & strings
    new_symoff, new_stroff, new_strsize = 0, 0, 0
    if symtab_cmd is not None:
        body = text_data[28 + symtab_cmd + 8 : 28 + symtab_cmd + 24]
        symoff, nsyms, stroff, strsize = struct.unpack('<4I', body)
        align_bytes(linkedit_data, 4)
        new_symoff = new_linkedit_fo + len(linkedit_data)
        
        # Copy symbols and update their n_value (address) to match new vmaddrs!
        sym_bytes = bytearray(mm[symoff : symoff + nsyms * 12])
        for s_i in range(nsyms):
            n_val = struct.unpack('<I', sym_bytes[s_i*12 + 8 : s_i*12 + 12])[0]
            if orig_text_vm <= n_val < orig_text_vm + new_text_vmsz:
                struct.pack_into('<I', sym_bytes, s_i*12 + 8, (n_val - orig_text_vm) + new_text_vm)
            elif orig_data_vm <= n_val < orig_data_vm + new_data_vmsz:
                struct.pack_into('<I', sym_bytes, s_i*12 + 8, (n_val - orig_data_vm) + new_data_vm)
        linkedit_data += sym_bytes
        
        max_strx = 0
        for s_idx in range(nsyms):
            n_strx = struct.unpack('<I', sym_bytes[s_idx*12 : s_idx*12 + 4])[0]
            if n_strx > max_strx and n_strx < strsize:
                max_strx = n_strx
        end = mm.find(b'\x00', stroff + max_strx)
        needed_strsize = (end - stroff) + 1 if end != -1 else min(strsize, max_strx + 1024)
        align_bytes(linkedit_data, 4)
        new_stroff = new_linkedit_fo + len(linkedit_data)
        new_strsize = needed_strsize
        linkedit_data += mm[stroff : stroff + needed_strsize]
        
    align_bytes(linkedit_data, 4096)
    new_linkedit_fsz = len(linkedit_data)
    new_linkedit_vmsz = (new_linkedit_fsz + 4095) & ~4095
    
    # Patch Mach-O headers in text_data
    struct.pack_into('<I', text_data, 24, new_flags)
    
    # __TEXT segment
    t_lc = 28 + text_seg['lc_pos']
    struct.pack_into('<IIII', text_data, t_lc + 24, new_text_vm, new_text_vmsz, new_text_fo, new_text_fsz)
    for s_idx in range(text_seg['nsects']):
        s_off_pos = 28 + text_seg['sects_pos'] + s_idx * 68 + 32
        saddr = struct.unpack('<I', text_data[s_off_pos : s_off_pos + 4])[0]
        new_saddr = (saddr - orig_text_vm) + new_text_vm
        new_soff = (saddr - orig_text_vm) + new_text_fo
        struct.pack_into('<II', text_data, s_off_pos, new_saddr, struct.unpack('<I', text_data[s_off_pos+4:s_off_pos+8])[0])
        struct.pack_into('<I', text_data, s_off_pos + 8, new_soff)
        
    # __DATA segment
    d_lc = 28 + data_seg['lc_pos']
    struct.pack_into('<IIII', text_data, d_lc + 24, new_data_vm, new_data_vmsz, new_data_fo, new_data_fsz)
    for s_idx in range(data_seg['nsects']):
        s_off_pos = 28 + data_seg['sects_pos'] + s_idx * 68 + 32
        saddr = struct.unpack('<I', text_data[s_off_pos : s_off_pos + 4])[0]
        new_saddr = (saddr - orig_data_vm) + new_data_vm
        new_soff = (saddr - orig_data_vm) + new_data_fo
        struct.pack_into('<II', text_data, s_off_pos, new_saddr, struct.unpack('<I', text_data[s_off_pos+4:s_off_pos+8])[0])
        struct.pack_into('<I', text_data, s_off_pos + 8, new_soff)
        
    # __LINKEDIT segment
    l_lc = 28 + linkedit_seg['lc_pos']
    struct.pack_into('<IIII', text_data, l_lc + 24, new_linkedit_vm, new_linkedit_vmsz, new_linkedit_fo, new_linkedit_fsz)
    
    # LC_DYLD_INFO_ONLY
    if dyld_info_cmd is not None:
        info_lc = 28 + dyld_info_cmd + 8
        struct.pack_into('<10I', text_data, info_lc,
                         new_rebase_off, new_rebase_sz,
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
    print(f"Successfully generated {out_file} (len={len(final_data)})!")
