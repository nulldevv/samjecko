export PATH := $(THEOS)/toolchain/linux/iphone/bin:$(THEOS)/bin:$(PATH)

TARGET ?= iphone:clang:9.3:5.0
ARCHS := armv7
DEBUG ?= 0

THEOS_PACKAGE_SCHEME =
THEOS_PLATFORM_DEB_COMPRESSION_TYPE ?= gzip

THEOS_DEVICE_USER ?= root

include $(THEOS)/makefiles/common.mk

# iOS 5 exports NSObject from CoreFoundation, while the newer SDK places it in
# libobjc. Resolve just these two symbols by name across the supported systems.
IOS5_LINK_DIR := $(THEOS_PROJECT_DIR)/.theos/ios5-link
_THEOS_INTERNAL_LDFLAGS += -L"$(IOS5_LINK_DIR)" -Wl,-U,'_OBJC_CLASS_$$_NSObject' -Wl,-U,'_OBJC_METACLASS_$$_NSObject'

before-all::
	mkdir -p "$(IOS5_LINK_DIR)"
	sed 's/_NSObject, //g; s/_NSObject\.isa, //g' "$(THEOS_SDKS_PATH)/iPhoneOS9.3.sdk/usr/lib/libobjc.A.tbd" > "$(IOS5_LINK_DIR)/libobjc.A.tbd"
	ln -sf libobjc.A.tbd "$(IOS5_LINK_DIR)/libobjc.tbd"

APPLICATION_NAME := Redditor

Redditor_FILES := $(wildcard src/*.m) $(wildcard src/*/*.m) vendor/mbedtls_glue.c $(wildcard vendor/mbedtls/library/*.c)
Redditor_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore Security SystemConfiguration CoreText ImageIO AVFoundation AudioToolbox
Redditor_CFLAGS := -Isrc -Isrc/Net -Isrc/Util -Ivendor -Ivendor/mbedtls/include -Ivendor/mbedtls/library -Wno-error -Isrc/Model -Isrc/UI -Isrc/Util \
                   -Os -fvisibility=hidden -Wall \
                   -Wno-unused-variable -Wno-unused-function -Wno-unused-parameter \
                   -Wno-deprecated-declarations -Wno-unknown-warning-option

Redditor_OBJCFLAGS := -fobjc-arc -Wno-unguarded-availability

Redditor_LDFLAGS := -lz

include $(THEOS)/makefiles/application.mk

RD_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/Redditor.app
RD_STAGED_BIN := $(RD_STAGED_APP)/Redditor

after-stage::
	install_name_tool -change /System/Library/Frameworks/CFNetwork.framework/CFNetwork /System/Library/Frameworks/Foundation.framework/Foundation "$(RD_STAGED_BIN)" || true
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(RD_STAGED_BIN)"

before-package::
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /Applications/Redditor.app 2>/dev/null || true' \
		'chmod 0755 /Applications/Redditor.app/Redditor 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && uicache' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
