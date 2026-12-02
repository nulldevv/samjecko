# Wasp - MusicBee Remote client for iOS 6. One source tree, two packages (Theos):
#   make package                               armv7 for iOS 6.x (the iOS 9.3 SDK, deployment target 6.0)
#   make package THEOS_PACKAGE_SCHEME=rootless arm64 for iOS 14-17 (the iOS 16.5 SDK, deployment target 14.0):
#                                              the .deb for rootless jailbreaks, the IPA for TrollStore
# (`make clean` between the two; CI builds both, see .github/workflows/build.yml)

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
TARGET := iphone:clang:16.5:14.0
ARCHS := arm64
else
TARGET := iphone:clang:6.1:6.0
ARCHS := armv7
endif
DEBUG ?= 0

# Set THEOS_DEVICE_IP explicitly when installing to your own device.
THEOS_DEVICE_USER ?= root

export PATH := $(THEOS)/toolchain/linux/iphone/bin:$(THEOS)/bin:$(PATH)

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME := Wasp

Wasp_FILES := $(wildcard src/*.m) $(wildcard src/*/*.m)

Wasp_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore CFNetwork Security AudioToolbox

# Flags for every C-family file
Wasp_CFLAGS := -Isrc -Isrc/Model -Isrc/Net -Isrc/Theme -Isrc/UI -Isrc/Util \
               -Os -fvisibility=hidden \
               -Wall -Wno-unused-variable -Wno-unused-function -Wno-unused-but-set-variable \
               -Wno-deprecated-declarations -Wno-unknown-warning-option \
               -Wno-nullability-completeness -Wno-nullability-completeness-on-arrays -Wno-error

Wasp_OBJCFLAGS := -fobjc-arc -Wunguarded-availability -include UIKit/UIKit.h

Wasp_LDFLAGS := -lz

include $(THEOS)/makefiles/application.mk

WASP_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/Wasp.app

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
after-stage::
	python3 "$(THEOS_PROJECT_DIR)/tools/modern_bundle.py" "$(WASP_STAGED_APP)"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements-arm64.xml" "$(WASP_STAGED_APP)/Wasp"

before-package::
	sed -i -e 's/^Depends: .*/Depends: firmware (>= 15.0)/' "$(THEOS_STAGING_DIR)/DEBIAN/control"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && { uicache -p /var/jb/Applications/Wasp.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
endif
