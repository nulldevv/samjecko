with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct

# SBAssistantController string was at 0x20aa50 in __TEXT (fileoff 0x209a50)
str_vm = 0x20aa50

# Search for any movw/movt calculating str_vm
text_start = 0x4188 - 0x1000
text_end = 0x1b0a9c - 0x1000

for off in range(text_start, text_end - 8, 2):
    w1, w2 = struct.unpack('<HH', buf[off:off+4])
    if (w1 & 0xfbf0) == 0xf240 and off + 4 < text_end:
        w3, w4 = struct.unpack('<HH', buf[off+4:off+8])
        if (w3 & 0xfbf0) == 0xf2c0:
            rd1 = (w2 >> 8) & 0xf
            rd2 = (w4 >> 8) & 0xf
            if rd1 == rd2:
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
                if off + 8 < text_end:
                    w5 = struct.unpack('<H', buf[off+8:off+10])[0]
                    if (w5 & 0xfff8) == 0x4478 and (w5 & 7) == rd1:
                        pc = 0x1000 + off + 8 + 4
                        calc = (imm32 + pc) & 0xffffffff
                        if calc == str_vm:
                            vm = 0x1000 + off
                            print(f"Found code referencing string 'SBAssistantController' at VM {hex(vm)}")
