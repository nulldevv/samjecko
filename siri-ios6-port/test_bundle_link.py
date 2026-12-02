import ctypes

lib = ctypes.CDLL(None)

# NSCreateObjectFileImageFromFile
# enum NSObjectFileImageReturnCode NSCreateObjectFileImageFromFile(const char *pathName, NSObjectFileImage *objectFileImage);
NSCreateObjectFileImageFromFile = lib.NSCreateObjectFileImageFromFile
NSCreateObjectFileImageFromFile.restype = ctypes.c_int
NSCreateObjectFileImageFromFile.argtypes = [ctypes.c_char_p, ctypes.POINTER(ctypes.c_void_p)]

# NSLinkModule
# NSModule NSLinkModule(NSObjectFileImage objectFileImage, const char *moduleName, unsigned long options);
NSLinkModule = lib.NSLinkModule
NSLinkModule.restype = ctypes.c_void_p
NSLinkModule.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_ulong]

# NSLinkEditError
# void NSLinkEditError(NSLinkEditErrors *c, int *errorNumber, const char **fileName, const char **errorString);
NSLinkEditError = lib.NSLinkEditError
NSLinkEditError.argtypes = [ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_char_p), ctypes.POINTER(ctypes.c_char_p)]

path = "/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant"
img = ctypes.c_void_p()
code = NSCreateObjectFileImageFromFile(path, ctypes.byref(img))
print "NSCreateObjectFileImageFromFile code:", code
# 1 = NSObjectFileImageSuccess

if code == 1:
    mod = NSLinkModule(img, path, 0)
    print "NSLinkModule mod:", hex(mod) if mod else "FAILED"
    if not mod:
        err_c = ctypes.c_int()
        err_no = ctypes.c_int()
        fname = ctypes.c_char_p()
        err_str = ctypes.c_char_p()
        NSLinkEditError(ctypes.byref(err_c), ctypes.byref(err_no), ctypes.byref(fname), ctypes.byref(err_str))
        print "NSLinkEditError:", err_str.value, "file:", fname.value
else:
    err_c = ctypes.c_int()
    err_no = ctypes.c_int()
    fname = ctypes.c_char_p()
    err_str = ctypes.c_char_p()
    NSLinkEditError(ctypes.byref(err_c), ctypes.byref(err_no), ctypes.byref(fname), ctypes.byref(err_str))
    print "Image error:", err_str.value, "file:", fname.value
