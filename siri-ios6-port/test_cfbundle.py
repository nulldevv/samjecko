import ctypes

cf = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')

# CFURLRef CFURLCreateWithFileSystemPath(CFAllocatorRef allocator, CFStringRef filePath, CFURLPathStyle pathStyle, Boolean isDirectory);
# CFBundleRef CFBundleCreate(CFAllocatorRef allocator, CFURLRef bundleURL);
# Boolean CFBundleLoadExecutableAndReturnError(CFBundleRef bundle, CFErrorRef *error);

cfstr = cf.__CFStringMakeConstantString
url = cf.CFURLCreateWithFileSystemPath(None, cfstr("/System/Library/SpringBoardPlugins/Assistant.uibundle"), 0, True)
bundle = cf.CFBundleCreate(None, url)
print "CFBundle:", hex(bundle) if bundle else "NULL"

err = ctypes.c_void_p()
ok = cf.CFBundleLoadExecutableAndReturnError(bundle, ctypes.byref(err))
print "CFBundleLoadExecutableAndReturnError ok:", ok

if not ok and err:
    desc = cf.CFErrorCopyDescription(err)
    # CFStringGetCString
    buf = ctypes.create_string_buffer(1024)
    cf.CFStringGetCString(desc, buf, 1024, 0x08000100) # UTF8
    print "CFError Description:", buf.value
    
    # Check CFErrorCopyFailureReason
    reason = cf.CFErrorCopyFailureReason(err)
    if reason:
        cf.CFStringGetCString(reason, buf, 1024, 0x08000100)
        print "CFError Reason:", buf.value
