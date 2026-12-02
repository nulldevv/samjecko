import ctypes

# 0x35ebf998 + 2 is movw r0, 0xd066; movt r0, 0x615; add r0, pc (pc is +16 = 0x35ebf9a8)
# offset = 0x0615d066
# r0 = 0x35ebf9a8 + 0x0615d066 = 0x3c01ca0e
# Let's inspect the pointer at that address
p = (ctypes.c_void_p).from_address(0x35ebf998 + 4)
print "Let's read string using dladdr or cfstr:"
objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')
cf = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')

# Let's call GSSystemHasCapability("assistant") directly!
gs = ctypes.cdll.LoadLibrary('/System/Library/PrivateFrameworks/GraphicsServices.framework/GraphicsServices')
cfstr = cf.__CFStringMakeConstantString
asst_str = cfstr("assistant")
dict_str = cfstr("dictation")
print "GSSystemHasCapability('assistant'):", gs.GSSystemHasCapability(asst_str)
print "GSSystemHasCapability('dictation'):", gs.GSSystemHasCapability(dict_str)
