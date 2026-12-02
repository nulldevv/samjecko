> Historical development snapshot. Build/status claims below were not revalidated during migration. Read BUILD-LOCAL.md before using diagnostic tools.

# iOS 6 Modern Features

A modular jailbreak tweak that brings modern iOS features to iOS 6.x devices, featuring:
- Control Center with gesture activation
- Battery monitoring module
- Keyboard and text handling enhancements
- Existing modules: Flashlight, Bluetooth, Wi-Fi
- PreferenceLoader integration with Settings.app
- English and Czech localization

## Features Implemented

✅ Control Center (swipe-up gesture, brightness slider, toggles)
✅ Battery Monitoring (level, state, low power indicator)
✅ Keyboard Enhancements foundation
✅ Text Handling foundation
✅ Flashlight (LED torch control)
✅ Bluetooth Toggle
✅ Wi-Fi Toggle
✅ Test Module (infrastructure verification)

## Build Status

All modules compile successfully for armv7 iOS 6.0
Debian package generated: `com.local.ios6modernfeatures_0.1.0-4+debug_iphoneos-arm.deb`

## Note

This implementation followed continuous development mode - features were built and compiled but not tested on actual device. Refer to `modules_skipped_checks_risks.md` for details on what validation was deferred.

See `FEATURES.md` for detailed implementation status and `CHANGELOG.md` for version history.

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 6.1 for the classic build from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
