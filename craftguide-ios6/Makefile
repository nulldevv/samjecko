export PATH := $(THEOS)/toolchain/linux/iphone/bin:$(THEOS)/bin:$(PATH)

TARGET ?= iphone:clang:9.3:5.0
ARCHS := armv7
DEBUG ?= 0

THEOS_PACKAGE_SCHEME =
THEOS_PLATFORM_DEB_COMPRESSION_TYPE ?= gzip

THEOS_DEVICE_USER ?= root

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME := CraftGuide

CraftGuide_FILES := $(wildcard src/*.m) $(wildcard src/*/*.m)
CraftGuide_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore
CraftGuide_CFLAGS := -Isrc -Isrc/Model -Isrc/UI -Isrc/Util \
                    -Os -fvisibility=hidden -Wall \
                    -Wno-unused-variable -Wno-unused-function -Wno-unused-parameter \
                    -Wno-deprecated-declarations -Wno-unknown-warning-option

CraftGuide_OBJCFLAGS := -fobjc-arc -Wno-unguarded-availability

include $(THEOS)/makefiles/application.mk

CG_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/CraftGuide.app
CG_STAGED_BIN := $(CG_STAGED_APP)/CraftGuide

after-stage::
	install_name_tool -change /System/Library/Frameworks/CFNetwork.framework/CFNetwork /System/Library/Frameworks/Foundation.framework/Foundation "$(CG_STAGED_BIN)" || true
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(CG_STAGED_BIN)"

before-package::
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /Applications/CraftGuide.app 2>/dev/null || true' \
		'chmod 0755 /Applications/CraftGuide.app/CraftGuide 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && uicache' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
