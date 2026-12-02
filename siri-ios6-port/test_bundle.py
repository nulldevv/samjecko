from __future__ import with_statement
import ctypes

ctypes.cdll.LoadLibrary('/System/Library/Frameworks/Foundation.framework/Foundation')
objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')
objc.objc_getClass.restype = ctypes.c_void_p
objc.sel_registerName.restype = ctypes.c_void_p
objc.objc_msgSend.restype = ctypes.c_void_p

def sel(name): return objc.sel_registerName(name)
def cls(name): return objc.objc_getClass(name)
def msg(target, selector, *args): return objc.objc_msgSend(target, sel(selector), *args)

NSString = cls('NSString')
bundlePath = msg(NSString, 'stringWithUTF8String:', '/System/Library/SpringBoardPlugins/Assistant.uibundle')

NSBundle = cls('NSBundle')
bundle = msg(NSBundle, 'bundleWithPath:', bundlePath)
err_ptr = ctypes.c_void_p(0)
ok = msg(bundle, 'loadAndReturnError:', ctypes.byref(err_ptr))
print "load result:", ok

pcls = msg(bundle, 'principalClass')
print "principalClass ptr:", hex(pcls) if pcls else "None"
if pcls:
    cname = ctypes.c_char_p(objc.class_getName(pcls)).value
    print "principalClass name:", cname
