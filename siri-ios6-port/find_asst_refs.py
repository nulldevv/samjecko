with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct
import re

# Look for selector references or class references to SBAssistantController
# SBAssistantController class_t is at 0x259050
# SBAssistantController metaclass_t is at 0x25903c
# classref is at 0x25803c

print("Searching for references to classref 0x25803c in data...")
for i in range(0, len(buf)-4, 4):
    val = struct.unpack('<I', buf[i:i+4])[0]
    if val == 0x25803c:
        print(f"Direct pointer at fileoff {hex(i)}")

# Now search in text for any PC-relative calculation of 0x25803c
# In thumb-2:
# movw rX, #(0x25803c - pc - 4)&0xffff
# movt rX, #(0x25803c - pc - 4)>>16
# add rX, pc
# Let's search all instructions in __TEXT.__text (0x4188 to 0x1b0a9c)
text_start = 0x4188 - 0x1000
text_end = 0x1b0a9c - 0x1000

for off in range(text_start, text_end - 8, 2):
    w1, w2 = struct.unpack('<HH', buf[off:off+4])
    # check movw: 1111 0 i 10 0100 imm4 0 rd imm3 c imm8
    if (w1 & 0xfbf0) == 0xf240 and off + 4 < text_end:
        w3, w4 = struct.unpack('<HH', buf[off+4:off+8])
        if (w3 & 0xfbf0) == 0xf2c0:
            # Check if same dest register
            rd1 = (w2 >> 8) & 0xf
            rd2 = (w4 >> 8) & 0xf
            if rd1 == rd2:
                # Decode imm16
                i1 = (w1 >> 10) & 1
                imm4_1 = w1 & 0xf
                imm3_1 = (w2 >> 12) & 0x7
                imm8_1 = w2 & 0xff
                low = (imm4_1 << 12) | (i1 << 11) | (imm3_1 << 8) | imm8_1
                
                i2 = (w3 >> 10) & 1
                imm4_2 = w3 & 0xf
                imm3_2 = (w4 >> 12) & 0x7
                imm8_2 = w4 & 0xff
                high = (imm4_2 << 12) | (i2 << 11) | (imm3_2 << 8) | imm8_2
                
                imm32 = (high << 16) | low
                # check add rX, pc at off+8
                if off + 8 < text_end:
                    w5 = struct.unpack('<H', buf[off+8:off+10])[0]
                    # add rd, pc is 0x4478 | rd
                    if (w5 & 0xfff8) == 0x4478 and (w5 & 7) == rd1:
                        pc = 0x1000 + off + 8 + 4
                        calc = (imm32 + pc) & 0xffffffff
                        if calc == 0x25803c:
                            vm = 0x1000 + off
                            print(f"Found code referencing SBAssistantController at VM {hex(vm)}")
