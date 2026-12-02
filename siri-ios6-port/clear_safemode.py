import ctypes
cf = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')
cf.CFStringCreateWithCString.restype = ctypes.c_void_p
def S(s): return cf.CFStringCreateWithCString(0, s, 0x08000100)

app = S("com.apple.springboard")
key = S("_MSSafeMode")
val = cf.CFPreferencesCopyAppValue(key, app)
print "Current _MSSafeMode:", val

cf.CFPreferencesSetAppValue(key, 0, app)
cf.CFPreferencesAppSynchronize(app)
print "Cleared _MSSafeMode!"
