from __future__ import with_statement
import ctypes

ctypes.cdll.LoadLibrary('/System/Library/PrivateFrameworks/SAObjects.framework/SAObjects')
ctypes.cdll.LoadLibrary('/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices')
ctypes.cdll.LoadLibrary('/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant')

objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')
objc.objc_getClassList.restype = ctypes.c_int
objc.sel_registerName.restype = ctypes.c_void_p
objc.class_respondsToSelector.restype = ctypes.c_byte
objc.class_getName.restype = ctypes.c_char_p
objc.objc_getMetaClass.restype = ctypes.c_void_p

sel = objc.sel_registerName('assistantIsSupportedForLanguageCode:error:')
num_classes = objc.objc_getClassList(None, 0)
classes = (ctypes.c_void_p * num_classes)()
objc.objc_getClassList(classes, num_classes)

found = []
for c in classes:
    name = objc.class_getName(c)
    if objc.class_respondsToSelector(c, sel):
        found.append((name, 'instance'))
    meta = objc.objc_getMetaClass(name)
    if meta and objc.class_respondsToSelector(meta, sel):
        found.append((name, 'class'))

print "Found classes for assistantIsSupportedForLanguageCode:error:", found
