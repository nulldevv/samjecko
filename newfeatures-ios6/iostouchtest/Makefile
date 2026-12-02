ARCHS = armv7
TARGET = iphone:clang:6.0:6.0
SYSROOT = $(THEOS)/sdks/iPhoneOS6.1.sdk

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = iostouchtest
iostouchtest_FILES = Tweak.xm
iostouchtest_FRAMEWORKS = Foundation UIKit
iostouchtest_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard 2>/dev/null; true"