ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
TARGET := iphone:clang:16.5:14.0
ARCHS := arm64
else
TARGET := iphone:clang:9.3:5.0
ARCHS := armv7
endif
DEBUG ?= 0

# (installing goes through tools/ipad.ps1 with the device address from tools/local.json)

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

APPLICATION_NAME := Vidbox

# vendor/mbedtls and vendor/libwebp are fetched by the CI (see .github/workflows/build.yml); only the decoder half
# of libwebp is needed, but its dsp and utils folders are compiled whole (the encoder parts are small and standalone)
Vidbox_FILES := $(wildcard src/*.m) $(wildcard src/*/*.m) \
                 vendor/mbedtls_glue.c \
                 $(wildcard vendor/mbedtls/library/*.c) \
                 $(wildcard vendor/libwebp/src/dec/*.c) \
                 $(wildcard vendor/libwebp/src/dsp/*.c) \
                 $(wildcard vendor/libwebp/src/utils/*.c)

Vidbox_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore CoreText Security ImageIO AVFoundation CoreMedia MediaPlayer AudioToolbox

# Flags for every C-family file (also the vendored mbedTLS and libwebp sources)
Vidbox_CFLAGS := -Isrc -Isrc/CV -Isrc/Net -Isrc/UI -Isrc/Util \
                  -Ivendor -Ivendor/mbedtls/include -Ivendor/mbedtls/library \
                  -Ivendor/libwebp -Ivendor/libwebp/src \
                  -I$(THEOS)/sdks/iPhoneOS9.3.sdk/usr/include/libxml2 -Os -fvisibility=hidden \
                  -Wall -Wno-unused-variable -Wno-unused-function -Wno-unused-but-set-variable \
                  -Wno-deprecated-declarations -Wno-unknown-warning-option \
                  -Wno-nullability-completeness -Wno-nullability-completeness-on-arrays -Wno-error

# Objective-C only: ARC; APIs newer than the deployment target are warnings here and turned into errors for our
# own sources by the pragma in src/CVCommon.h (vendored code only warns). src/Util/CVModern.m bridges the newer
# iOS on its own terms and opts out.
Vidbox_OBJCFLAGS := -fobjc-arc -Wunguarded-availability -Werror=unguarded-availability

# (the link map keeps every function's address after the binary is stripped: crash reports are read with it;
# one per architecture)
Vidbox_LDFLAGS := -lxml2 -lz -Wl,-map,$(THEOS_PROJECT_DIR)/Vidbox-link-$(firstword $(ARCHS)).map

include $(THEOS)/makefiles/application.mk

VIDBOX_STAGED_APP := $(THEOS_STAGING_DIR)/Applications/Vidbox.app
VIDBOX_STAGED_BIN := $(VIDBOX_STAGED_APP)/Vidbox

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
# The arm64 bundle: iOS 14.0+, arm64 required, a launch screen the system draws instead of the iOS 6 launch
# images (tools/modern_bundle.py), signed again with the entitlements afterwards.
after-stage::
	python3 "$(THEOS_PROJECT_DIR)/tools/modern_bundle.py" "$(VIDBOX_STAGED_APP)"
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements-arm64.xml" "$(VIDBOX_STAGED_BIN)"
# The .deb is for rootless jailbreaks (iOS 15 and newer; Theos sets Architecture: iphoneos-arm64 and the /var/jb
# prefix itself) and tells the home screen about the app when installed or removed. (The control file's own
# Depends line bounds the 32-bit package to iOS 6-10.)
before-package::
	sed -i -e 's/^Depends: .*/Depends: firmware (>= 15.0)/' "$(THEOS_STAGING_DIR)/DEBIAN/control"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = configure ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && { uicache -p /var/jb/Applications/Vidbox.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1; }' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postinst"
	printf '%s\n' '#!/bin/sh' '[ "$$1" = remove ] || exit 0' \
		'command -v uicache >/dev/null 2>&1 && uicache -a >/dev/null 2>&1' \
		'exit 0' > "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
else
after-stage::
	ldid -S"$(THEOS_PROJECT_DIR)/entitlements.xml" "$(VIDBOX_STAGED_BIN)"
before-package::
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN"
	chmod 0755 "$(THEOS_STAGING_DIR)/DEBIAN/postinst" "$(THEOS_STAGING_DIR)/DEBIAN/postrm"
endif
