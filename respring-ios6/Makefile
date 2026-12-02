ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
TARGET := iphone:clang:16.5:14.0
ARCHS := arm64
else
TARGET := iphone:clang:9.3:5.0
ARCHS := armv7
endif
DEBUG ?= 0

# Set THEOS_DEVICE_IP explicitly when installing to your own device.
THEOS_DEVICE_USER ?= root

include $(THEOS)/makefiles/common.mk

ifneq ($(THEOS_PACKAGE_SCHEME),rootless)
# NSObject moved between CoreFoundation and libobjc. Let dyld resolve only
# these two symbols by name, leaving the other imports tied to their libraries.
IOS5_LINK_DIR := $(THEOS_PROJECT_DIR)/.theos/ios5-link
_THEOS_INTERNAL_LDFLAGS += -L"$(IOS5_LINK_DIR)" -Wl,-U,'_OBJC_CLASS_$$_NSObject' -Wl,-U,'_OBJC_METACLASS_$$_NSObject'

before-all::
	mkdir -p "$(IOS5_LINK_DIR)"
	sed 's/_NSObject, //g; s/_NSObject\.isa, //g' "$(THEOS_SDKS_PATH)/iPhoneOS9.3.sdk/usr/lib/libobjc.A.tbd" > "$(IOS5_LINK_DIR)/libobjc.A.tbd"
	ln -sf libobjc.A.tbd "$(IOS5_LINK_DIR)/libobjc.tbd"
endif

APPLICATION_NAME := Respring

Respring_FILES := $(wildcard src/*.m)
Respring_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore
Respring_CFLAGS := -Isrc -Os -fvisibility=hidden -Wall -Wno-unused-variable -Wno-unused-function \
                   -Wno-deprecated-declarations -Wno-unknown-warning-option -Wno-unused-parameter \
                   -Wno-enum-conversion -Wno-unguarded-availability -Wno-error
Respring_OBJCFLAGS := -fobjc-arc -Wno-unguarded-availability -Wno-enum-conversion

include $(THEOS)/makefiles/application.mk

Respring_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/Respring.app
Respring_STAGED_BIN := $(Respring_STAGED_APP)/Respring

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
after-stage::
	mkdir -p "$(THEOS_STAGING_DIR)/var/jb/usr/bin"
	ln -sf /var/jb/Applications/Respring.app/Respring "$(THEOS_STAGING_DIR)/var/jb/usr/bin/respring"
	cp "$(THEOS_PROJECT_DIR)/Resources/Info.plist" "$(Respring_STAGED_APP)/Info.plist"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements-arm64.xml" "$(Respring_STAGED_BIN)"
before-package::
	sed -i -e 's/^Depends: .*/Depends: firmware (>= 15.0)/' "$(THEOS_STAGING_DIR)/DEBIAN/control"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /var/jb/Applications/Respring.app 2>/dev/null || true' \
		'chmod 0755 /var/jb/Applications/Respring.app/Respring 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && { uicache -p /var/jb/Applications/Respring.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'rm -f /var/jb/usr/bin/respring 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
else
after-stage::
	mkdir -p "$(THEOS_STAGING_DIR)/usr/bin"
	ln -sf /Applications/Respring.app/Respring "$(THEOS_STAGING_DIR)/usr/bin/respring"
	cp "$(THEOS_PROJECT_DIR)/Resources/Info.plist" "$(Respring_STAGED_APP)/Info.plist"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(Respring_STAGED_BIN)"
before-package::
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /Applications/Respring.app 2>/dev/null || true' \
		'chmod 0755 /Applications/Respring.app/Respring 2>/dev/null || true' \
		'if id mobile >/dev/null 2>&1; then su - mobile -c "uicache -p /Applications/Respring.app 2>/dev/null || uicache -a 2>/dev/null || true" 2>/dev/null || true; else command -v uicache >/dev/null 2>&1 && { uicache -p /Applications/Respring.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }; fi' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'rm -f /usr/bin/respring 2>/dev/null || true' \
		'if id mobile >/dev/null 2>&1; then su - mobile -c "uicache -a 2>/dev/null || true" 2>/dev/null || true; else command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1; fi' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
endif
