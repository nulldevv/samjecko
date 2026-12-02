TARGET = iphone:clang:6.1:6.0
ARCHS = armv7

THEOS_PACKAGE_SCHEME =
THEOS_PLATFORM_DEB_COMPRESSION_TYPE = lzma

include $(THEOS)/makefiles/common.mk

# ============================================================
# MAIN TWEAK - SpringBoard injection
# ============================================================
TWEAK_NAME = IOS6ModernFeatures

IOS6ModernFeatures_FILES = \
    Tweak.x \
    Modules/ModuleManager.m \
    Modules/BaseModule.m \
    Modules/FlashlightModule.m \
    Modules/TestModule.m \
    Modules/WiFiModule.m \
    Modules/BluetoothModule.m \
    Modules/ControlCenterModule.m \
    Modules/ControlCenterHook.xm \
    Modules/BatteryModule.m \
    Modules/KeyboardModule.m \
    Modules/TextHandlingModule.m \
    Modules/CameraModule.m \
    Modules/PrivacyModule.m \
    Modules/FileManagementModule.m \
    Modules/CallBlockingModule.m \
    Modules/ClipboardModule.m \
    Modules/BedtimeModule.m

IOS6ModernFeatures_FRAMEWORKS = Foundation UIKit CoreGraphics AVFoundation
IOS6ModernFeatures_PRIVATE_FRAMEWORKS = SpringBoardServices MobileWiFi BluetoothManager
IOS6ModernFeatures_CFLAGS = -fno-objc-arc -I$(THEOS_PROJECT_DIR)/include
IOS6ModernFeatures_LDFLAGS = -lsubstrate

include $(THEOS_MAKE_PATH)/tweak.mk

# ============================================================
# PREFERENCE BUNDLE - Settings.app integration
# ============================================================
BUNDLE_NAME = IOS6ModernFeaturesPrefs

IOS6ModernFeaturesPrefs_FILES = \
    Preferences/IOS6ModernFeaturesPrefsListController.m \
    Preferences/Modules/IOS6ModernFeaturesPrefsModuleCell.m

IOS6ModernFeaturesPrefs_FRAMEWORKS = Foundation UIKit CoreGraphics AVFoundation
IOS6ModernFeaturesPrefs_PRIVATE_FRAMEWORKS = Preferences
IOS6ModernFeaturesPrefs_INSTALL_PATH = /Library/PreferenceBundles
IOS6ModernFeaturesPrefs_CFLAGS = -fno-objc-arc -I$(THEOS_PROJECT_DIR)/include

include $(THEOS_MAKE_PATH)/bundle.mk

# ============================================================
# PRELOADER REGISTRATION - PreferenceLoader entry
# ============================================================
internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp $(THEOS_PROJECT_DIR)/Resources/entry.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/IOS6ModernFeatures.plist$(ECHO_END)
	# Copy PreferenceBundle resources
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceBundles/IOS6ModernFeaturesPrefs.bundle$(ECHO_END)
	$(ECHO_NOTHING)cp -R $(THEOS_PROJECT_DIR)/Preferences/Resources/* $(THEOS_STAGING_DIR)/Library/PreferenceBundles/IOS6ModernFeaturesPrefs.bundle/$(ECHO_END)

# ============================================================
# PACKAGE METADATA
# ============================================================
PACKAGE_VERSION = 0.1.0
PACKAGE_NAME = com.local.ios6modernfeatures

after-package::
	$(ECHO_NOTHING)mkdir -p $(THEOS_PROJECT_DIR)/packages$(ECHO_END)
	$(ECHO_NOTHING)cp -f $(THEOS_PACKAGE_DIR)/*.deb $(THEOS_PROJECT_DIR)/packages/ 2>/dev/null || true$(ECHO_END)