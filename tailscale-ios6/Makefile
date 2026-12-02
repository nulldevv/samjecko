# Tailscale - native Tailscale & Headscale client with kernel utun VPN for jailbroken iOS.
# Two package architectures (Theos):
#   make package                               armv7 for iOS 5.0-10.3 (the iOS 9.3 SDK, deployment target 5.0)
#   make package THEOS_PACKAGE_SCHEME=rootless arm64 for iOS 14-17 (the iOS 16.5 SDK, deployment target 14.0):
#                                              the .deb for rootless jailbreaks, the IPA for TrollStore
# (`make clean` between the two; CI builds both, see .github/workflows/build.yml)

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

APPLICATION_NAME := Tailscale

Tailscale_FILES := $(wildcard src/*.m) $(wildcard src/*/*.m) vendor/mbedtls_glue.c $(wildcard vendor/mbedtls/library/*.c) \
                   $(wildcard src/*/*.c) \
                   $(wildcard vendor/qrcodegen/*.c)

Tailscale_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore CoreText Security ImageIO
Tailscale_CFLAGS := -Isrc -Isrc/Model -Isrc/Net -Isrc/Tunnel -Isrc/UI -Isrc/Util \
                    -Ivendor -Ivendor/qrcodegen -Ivendor/mbedtls/include -Ivendor/mbedtls/library \
                    -Os -fvisibility=hidden -Wall -Wno-unused-variable -Wno-unused-function \
                    -Wno-deprecated-declarations -Wno-unknown-warning-option -Wno-unused-parameter \
                    -Wno-nullability-completeness -Wno-nullability-completeness-on-arrays -Wno-error
Tailscale_OBJCFLAGS := -fobjc-arc -Wno-unguarded-availability
Tailscale_LDFLAGS := -lz

include $(THEOS)/makefiles/application.mk

Tailscale_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/Tailscale.app
Tailscale_STAGED_BIN := $(Tailscale_STAGED_APP)/Tailscale
Tailscale_STAGED_HELPER := $(Tailscale_STAGED_APP)/tstunhelper

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
after-stage::
	clang -target arm64-apple-ios14.0 -isysroot "$(THEOS)/sdks/iPhoneOS16.5.sdk" -Os "$(THEOS_PROJECT_DIR)/tools/tstunhelper.c" -o "$(Tailscale_STAGED_HELPER)"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements-arm64.xml" "$(Tailscale_STAGED_HELPER)"
	python3 "$(THEOS_PROJECT_DIR)/tools/modern_bundle.py" "$(Tailscale_STAGED_APP)"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements-arm64.xml" "$(Tailscale_STAGED_BIN)"
before-package::
	sed -i -e 's/^Depends: .*/Depends: firmware (>= 15.0)/' "$(THEOS_STAGING_DIR)/DEBIAN/control"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /var/jb/Applications/Tailscale.app 2>/dev/null || true' \
		'chmod 0755 /var/jb/Applications/Tailscale.app/Tailscale 2>/dev/null || true' \
		'chmod 4755 /var/jb/Applications/Tailscale.app/tstunhelper 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && { uicache -p /var/jb/Applications/Tailscale.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
else
after-stage::
	clang -target armv7-apple-ios5.0 -isysroot "$(THEOS)/sdks/iPhoneOS9.3.sdk" -Os "$(THEOS_PROJECT_DIR)/tools/tstunhelper.c" -o "$(Tailscale_STAGED_HELPER)"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(Tailscale_STAGED_HELPER)"
	install_name_tool -change /System/Library/Frameworks/CFNetwork.framework/CFNetwork /System/Library/Frameworks/Foundation.framework/Foundation "$(Tailscale_STAGED_BIN)" || true
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(Tailscale_STAGED_BIN)"
before-package::
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /Applications/Tailscale.app 2>/dev/null || true' \
		'chmod 0755 /Applications/Tailscale.app/Tailscale 2>/dev/null || true' \
		'chmod 4755 /Applications/Tailscale.app/tstunhelper 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && { uicache -p /Applications/Tailscale.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
endif
