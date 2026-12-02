# PCAPiOS - Network request inspector & packet capture utility for iOS 5-10 and iOS 14-17.
# One source tree, two packages (Theos):
#   make package                               armv7 for iOS 5-10 (the iOS 9.3 SDK, deployment target 5.0)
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

APPLICATION_NAME := PCAPiOS

PCAPiOS_FILES := $(wildcard src/*.m) \
                 $(wildcard src/Model/*.m) \
                 $(wildcard src/Net/*.m) \
                 $(wildcard src/Theme/*.m) \
                 $(wildcard src/UI/*.m) \
                 $(wildcard src/Util/*.m) \
                 vendor/mbedtls_glue.c \
                 $(wildcard vendor/mbedtls/library/*.c)

PCAPiOS_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore AudioToolbox AVFoundation Security SystemConfiguration

# Flags for every C-family file (also the vendored mbedTLS sources)
PCAPiOS_CFLAGS := -Isrc -Isrc/Model -Isrc/Net -Isrc/Theme -Isrc/UI -Isrc/Util -Isrc/Hook \
                  -Ivendor -Ivendor/mbedtls/include -Ivendor/mbedtls/library \
                  -Os -fvisibility=hidden \
                  -Wall -Wno-unused-variable -Wno-unused-function -Wno-unused-but-set-variable \
                  -Wno-deprecated-declarations -Wno-unknown-warning-option -Wno-unused-parameter \
                  -Wno-nullability-completeness -Wno-nullability-completeness-on-arrays -Wno-error

# Objective-C only: ARC; APIs newer than the deployment target are turned into errors by src/PCCommon.h
PCAPiOS_OBJCFLAGS := -fobjc-arc -Wunguarded-availability -include UIKit/UIKit.h

PCAPiOS_LDFLAGS := -lz

include $(THEOS)/makefiles/application.mk

# In-process network capture hook (loaded by MobileSubstrate / CydiaSubstrate into apps & daemons)
TWEAK_NAME := PCAPiOSHook

PCAPiOSHook_FILES := src/Hook/PCAPiOSHook.m
PCAPiOSHook_FRAMEWORKS := Foundation Security
PCAPiOSHook_CFLAGS := -Isrc -Isrc/Hook -Os -fvisibility=hidden \
                      -Wall -Wno-unused-variable -Wno-unused-function \
                      -Wno-deprecated-declarations -Wno-unknown-warning-option -Wno-unused-parameter \
                      -Wno-nullability-completeness -Wno-nullability-completeness-on-arrays -Wno-error
PCAPiOSHook_OBJCFLAGS := -fobjc-arc -Wunguarded-availability

include $(THEOS_MAKE_PATH)/tweak.mk

PCAPIOS_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/PCAPiOS.app
PCAPIOS_STAGED_BIN := $(PCAPIOS_STAGED_APP)/PCAPiOS
PCAPIOS_STAGED_DYLIB := $(THEOS_STAGING_DIR)/Library/MobileSubstrate/DynamicLibraries/PCAPiOSHook.dylib

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
after-stage::
	python3 "$(THEOS_PROJECT_DIR)/tools/modern_bundle.py" "$(PCAPIOS_STAGED_APP)"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements-arm64.xml" "$(PCAPIOS_STAGED_BIN)"
	if [ -f "$(PCAPIOS_STAGED_DYLIB)" ]; then ldid -S "$(PCAPIOS_STAGED_DYLIB)"; fi

before-package::
	sed -i -e 's/^Depends: .*/Depends: firmware (>= 15.0)/' "$(THEOS_STAGING_DIR)/DEBIAN/control"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'mkdir -p /var/tmp/pcapios && chmod 1777 /var/tmp/pcapios 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && { uicache -p /var/jb/Applications/PCAPiOS.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
else
# The iOS 9.3 SDK places the NSURL* loading classes in CFNetwork; on iOS 5/6 they live in Foundation and dyld aborts at
# launch when the binary asks CFNetwork for them. Point any CFNetwork load command at Foundation, then sign with ldid.
after-stage::
	install_name_tool -change /System/Library/Frameworks/CFNetwork.framework/CFNetwork /System/Library/Frameworks/Foundation.framework/Foundation "$(PCAPIOS_STAGED_BIN)" || true
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(PCAPIOS_STAGED_BIN)"
	if [ -f "$(PCAPIOS_STAGED_DYLIB)" ]; then \
		install_name_tool -change /System/Library/Frameworks/CFNetwork.framework/CFNetwork /System/Library/Frameworks/Foundation.framework/Foundation "$(PCAPIOS_STAGED_DYLIB)" || true; \
		ldid -S "$(PCAPIOS_STAGED_DYLIB)"; \
	fi
	mkdir -p "$(THEOS_STAGING_DIR)/DEBIAN"
	printf '%s\n' '#!/bin/sh' \
		'[ "$$1" = configure ] || exit 0' \
		'mkdir -p /var/tmp/pcapios && chmod 1777 /var/tmp/pcapios 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 || exit 0' \
		'if [ "$$(id -u 2>/dev/null)" = 0 ]; then su mobile -c uicache >/dev/null 2>&1 || su -c uicache mobile >/dev/null 2>&1; else uicache >/dev/null 2>&1; fi' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' \
		'[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 || exit 0' \
		'if [ "$$(id -u 2>/dev/null)" = 0 ]; then su mobile -c uicache >/dev/null 2>&1 || su -c uicache mobile >/dev/null 2>&1; else uicache >/dev/null 2>&1; fi' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
endif
