# TimeTable - public transport departures, delays and journey planning for jailbroken iOS 6 (armv7, universal).
# Data: Transitous (MOTIS) - open, worldwide. Own HTTP/TLS stack (Mbed TLS), as iOS 6 cannot talk to today's servers.
#   make package        armv7 for iOS 6.x (the iOS 6.1 or 9.3 SDK, deployment target 5.0)

export PATH := $(THEOS)/toolchain/linux/iphone/bin:$(THEOS)/bin:$(PATH)

TARGET ?= iphone:clang:6.1:5.0
ARCHS := armv7
DEBUG ?= 0

THEOS_PACKAGE_SCHEME =
THEOS_PLATFORM_DEB_COMPRESSION_TYPE ?= gzip

THEOS_DEVICE_USER ?= root

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME := TimeTable

TimeTable_FILES := $(wildcard src/*.m) $(wildcard src/*/*.m) vendor/mbedtls_glue.c $(wildcard vendor/mbedtls/library/*.c)

TimeTable_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore CoreLocation Security SystemConfiguration MediaPlayer CoreText ImageIO MapKit

TimeTable_CFLAGS := -Isrc -Isrc/Net -Isrc/Transit -Isrc/UI -Isrc/Util \
                -Ivendor -Ivendor/mbedtls/include -Ivendor/mbedtls/library \
                -Os -fvisibility=hidden \
                -Wall -Wno-unused-variable -Wno-unused-function -Wno-unused-but-set-variable \
                -Wno-deprecated-declarations -Wno-unknown-warning-option -Wno-unused-parameter \
                -Wno-nullability-completeness -Wno-nullability-completeness-on-arrays -Wno-error

# ARC; APIs newer than iOS 6 are errors in our own sources (pragma in src/TNCommon.h)
TimeTable_OBJCFLAGS := -fobjc-arc -Wno-unguarded-availability

TimeTable_LDFLAGS := -lz

include $(THEOS)/makefiles/application.mk

TT_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/TimeTable.app
TT_STAGED_BIN := $(TT_STAGED_APP)/TimeTable

# The iOS 9.3 SDK places NSURL* loading classes in CFNetwork; on iOS 6 they live in Foundation.
after-stage::
	install_name_tool -change /System/Library/Frameworks/CFNetwork.framework/CFNetwork /System/Library/Frameworks/Foundation.framework/Foundation "$(TT_STAGED_BIN)" || true
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(TT_STAGED_BIN)"

before-package::
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
