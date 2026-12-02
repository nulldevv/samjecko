import ctypes

objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')
ctypes.cdll.LoadLibrary('/System/Library/Frameworks/Foundation.framework/Foundation')
ctypes.cdll.LoadLibrary('/System/Library/Frameworks/UIKit.framework/UIKit')
ctypes.cdll.LoadLibrary('/System/Library/PrivateFrameworks/SAObjects.framework/SAObjects')

cats = [
    "NSBundle",
    "NSArray",
    "NSDate",
    "UIImage",
    "UIColor",
    "UILabel",
    "NSTimeZone",
    "SALocalSearchBusiness2",
    "SALocalSearchMapItem",
    "SALocalSearchLocation",
    "SALocalSearchReview",
]

for name in cats:
    cls = objc.objc_getClass(name)
    print "%-25s: 0x%x" % (name, cls if cls else 0)
