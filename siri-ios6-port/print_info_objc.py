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
path = msg(NSString, 'stringWithUTF8String:', '/System/Library/SpringBoardPlugins/Assistant.uibundle/Info.plist')
NSDictionary = cls('NSDictionary')
dict_obj = msg(NSDictionary, 'dictionaryWithContentsOfFile:', path)
desc = msg(dict_obj, 'description')
print ctypes.c_char_p(msg(desc, 'UTF8String')).value
