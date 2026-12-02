export PATH := $(THEOS)/toolchain/linux/iphone/bin:$(THEOS)/bin:$(PATH)

TARGET ?= iphone:clang:6.1:5.0
ARCHS := armv7
DEBUG ?= 0

THEOS_PACKAGE_SCHEME =
THEOS_PLATFORM_DEB_COMPRESSION_TYPE ?= gzip

THEOS_DEVICE_USER ?= root

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME := Lynxie

Lynxie_FILES := $(wildcard src/*.m) $(wildcard src/*/*.m) vendor/mbedtls_glue.c $(wildcard vendor/mbedtls/library/*.c)

Lynxie_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore Security SystemConfiguration CoreText ImageIO

Lynxie_CFLAGS := -Isrc -Isrc/Model -Isrc/Net -Isrc/UI -Isrc/Util \
                -Ivendor -Ivendor/mbedtls/include -Ivendor/mbedtls/library -include vendor/mbedtls_config_ios6.h \
                -Os -fvisibility=hidden \
                -Wall -Wno-unused-variable -Wno-unused-function -Wno-unused-but-set-variable \
                -Wno-deprecated-declarations -Wno-unknown-warning-option -Wno-unused-parameter \
                -Wno-nullability-completeness -Wno-nullability-completeness-on-arrays -Wno-error

Lynxie_OBJCFLAGS := -fobjc-arc -Wno-unguarded-availability

Lynxie_LDFLAGS := -lz

include $(THEOS)/makefiles/application.mk

LX_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/Lynxie.app
LX_STAGED_BIN := $(LX_STAGED_APP)/Lynxie

after-stage::
	install_name_tool -change /System/Library/Frameworks/CFNetwork.framework/CFNetwork /System/Library/Frameworks/Foundation.framework/Foundation "$(LX_STAGED_BIN)" || true
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(LX_STAGED_BIN)"

before-package::
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'chown -R root:wheel /Applications/Lynxie.app 2>/dev/null || true' \
		'chmod 0755 /Applications/Lynxie.app/Lynxie 2>/dev/null || true' \
		'command -v uicache >/dev/null 2>&1 && uicache' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
