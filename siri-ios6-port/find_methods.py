import re
import struct

with open("/tmp/SpringBoard_ipad2", "rb") as f:
    buf = f.read()

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack("<IIIIIII", buf[:28])
segments = []
offset = 28
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack("<II", buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split(b"\0")[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack("<IIII", buf[offset+24:offset+40])
        segments.append((segname, vmaddr, vmsize, fileoff, filesize))
    offset += cmdsize

def vm_to_file(vm):
    for seg, vmaddr, vmsize, fileoff, filesize in segments:
        if vmaddr <= vm < vmaddr + vmsize:
            return fileoff + (vm - vmaddr)
    return None

def file_to_vm(fo):
    for seg, vmaddr, vmsize, fileoff, filesize in segments:
        if fileoff <= fo < fileoff + filesize:
            return vmaddr + (fo - fileoff)
    return None

def read_ptr(vm):
    fo = vm_to_file(vm)
    if fo is not None and fo + 4 <= len(buf):
        return struct.unpack("<I", buf[fo:fo+4])[0]
    return None

def read_str(vm):
    fo = vm_to_file(vm)
    if fo is not None and fo < len(buf):
        end = buf.find(b"\0", fo)
        if end != -1:
            return buf[fo:end].decode("latin1", "ignore")
    return ""

# Find references to string "not supported or disabled"
str_off = buf.find(b"not supported or disabled")
str_vm = file_to_vm(str_off)
print("String VM:", hex(str_vm))

# Also search for shouldEnterAssistant selector
sel_off = buf.find(b"shouldEnterAssistant\0")
if sel_off != -1:
    sel_vm = file_to_vm(sel_off)
    print("shouldEnterAssistant sel VM:", hex(sel_vm))
    for m in re.finditer(re.escape(struct.pack("<I", sel_vm)), buf):
        print("selref at:", hex(file_to_vm(m.start())))

# Also search for _loadPlugin
sel_off = buf.find(b"_loadPlugin\0")
if sel_off != -1:
    sel_vm = file_to_vm(sel_off)
    print("_loadPlugin sel VM:", hex(sel_vm))
    for m in re.finditer(re.escape(struct.pack("<I", sel_vm)), buf):
        print("_loadPlugin selref at:", hex(file_to_vm(m.start())))

# Search for SBAssistantController method list
# In ObjC 32-bit: class SBAssistantController
asst_cls_str = buf.find(b"SBAssistantController\0")
print("SBAssistantController cstring at:", hex(file_to_vm(asst_cls_str)))

# Find references to SBAssistantController class name
cls_vm = file_to_vm(asst_cls_str)
for m in re.finditer(re.escape(struct.pack("<I", cls_vm)), buf):
    # This might be class_ro_t
    ro_vm = file_to_vm(m.start()) - 16 # name is at offset 16 in class_ro_t
    print("Potential class_ro_t at:", hex(ro_vm))
    # Look for class_t pointing to this ro_t (at offset 16)
    for m2 in re.finditer(re.escape(struct.pack("<I", ro_vm)), buf):
        cls_t_vm = file_to_vm(m2.start()) - 16
        print("Potential class_t at:", hex(cls_t_vm))
        # method list is in class_ro_t at offset 32 (or 20 for 32-bit: flags(4), instanceStart(4), instanceSize(4), reserved(4), ivarLayout(4), name(4), baseMethodList(4) or similar)
        # In 32-bit ObjC:
        # uint32_t flags; (0)
        # uint32_t instanceStart; (4)
        # uint32_t instanceSize; (8)
        # uint32_t ivarLayout; (12)
        # const char *name; (16)
        # const method_list_t *baseMethods; (20)
        baseMethods = read_ptr(ro_vm + 20)
        print("baseMethods ptr:", hex(baseMethods) if baseMethods else "None")
        if baseMethods:
            entsize_and_flags = read_ptr(baseMethods)
            count = read_ptr(baseMethods + 4)
            entsize = entsize_and_flags & 0xffff
            print(f"Method count: {count}, entsize: {entsize}")
            for i in range(min(count, 100)):
                meth = baseMethods + 8 + i * entsize
                name_ptr = read_ptr(meth)
                types_ptr = read_ptr(meth + 4)
                imp = read_ptr(meth + 8)
                print(f"  {read_str(name_ptr)} -> IMP {hex(imp)}")
