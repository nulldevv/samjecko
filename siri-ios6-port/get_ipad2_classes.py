import ctypes

objc = ctypes.cdll.LoadLibrary('/usr/lib/libobjc.A.dylib')
ctypes.cdll.LoadLibrary('/System/Library/Frameworks/UIKit.framework/UIKit')
ctypes.cdll.LoadLibrary('/System/Library/Frameworks/QuartzCore.framework/QuartzCore')

names = [
    "UIViewController",
    "UIView",
    "UITableViewCell",
    "UITableView",
    "UILabel",
    "UITextView",
    "CALayer",
    "UIImageView",
]

for name in names:
    cls = objc.objc_getClass(name)
    meta = objc.object_getClass(cls)
    print "%-20s: cls=%x, meta=%x" % (name, cls, meta)
