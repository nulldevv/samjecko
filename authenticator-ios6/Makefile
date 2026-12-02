# Authenticator - Offline 2FA Authenticator for classic iOS.
# Two package architectures (Theos):
#   make package                               armv7 for iOS 5.0-10.3 (the iOS 9.3 SDK, deployment target 5.0)
#   make package THEOS_PACKAGE_SCHEME=rootless arm64 for iOS 14-17 (the iOS 16.5 SDK, deployment target 14.0):
#                                              the .deb for rootless jailbreaks, the IPA for TrollStore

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

APPLICATION_NAME := Authenticator

Authenticator_FILES := $(wildcard src/*.m) $(wildcard src/*/*.m) $(wildcard src/*/*.c)
Authenticator_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore AudioToolbox AVFoundation Security
Authenticator_CFLAGS := -Isrc -Isrc/Model -Isrc/OTP -Isrc/UI -Isrc/Util \
                       -Os -fvisibility=hidden -Wall -Wno-unused-variable -Wno-unused-function \
                       -Wno-deprecated-declarations -Wno-unknown-warning-option -Wno-unused-parameter \
                       -Wno-nullability-completeness -Wno-nullability-completeness-on-arrays -Wno-error
Authenticator_OBJCFLAGS := -fobjc-arc -Wunguarded-availability
Authenticator_LDFLAGS := -lz

include $(THEOS)/makefiles/application.mk

Authenticator_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/Authenticator.app
Authenticator_STAGED_BIN := $(Authenticator_STAGED_APP)/Authenticator

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
after-stage::
	python3 "$(THEOS_PROJECT_DIR)/tools/modern_bundle.py" "$(Authenticator_STAGED_APP)"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements-arm64.xml" "$(Authenticator_STAGED_BIN)"
before-package::
	sed -i -e 's/^Depends: .*/Depends: firmware (>= 15.0)/' "$(THEOS_STAGING_DIR)/DEBIAN/control"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /var/jb/Applications/Authenticator.app 2>/dev/null || true' \
		'chmod 0755 /var/jb/Applications/Authenticator.app/Authenticator 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && { uicache -p /var/jb/Applications/Authenticator.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
else
after-stage::
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(Authenticator_STAGED_BIN)"
before-package::
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /Applications/Authenticator.app 2>/dev/null || true' \
		'chmod 0755 /Applications/Authenticator.app/Authenticator 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && { uicache -p /Applications/Authenticator.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
endif
