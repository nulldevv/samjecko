ARCHS = armv7
TARGET = iphone:clang:6.0:6.0
SYSROOT = $(THEOS)/sdks/iPhoneOS6.1.sdk

include $(THEOS)/makefiles/common.mk

TOOL_NAME = iostouchtool
iostouchtool_FILES = main.m
iostouchtool_FRAMEWORKS = Foundation
iostouchtool_LDFLAGS = -ldl
iostouchtool_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/tool.mk

after-install::
	install.exec "killall -9 iostouchtool 2>/dev/null; true"