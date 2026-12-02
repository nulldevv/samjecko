# Build Instructions

## Prerequisites
- Windows Subsystem for Linux (WSL) with Ubuntu
- Theos installed at `/path/to/theos`
- iOS 6.0 SDK (included with Theos)
- Basic Unix/Linux command line knowledge

## Environment Setup
1. Ensure WSL is installed and running
2. Clone/copy this repository to WSL filesystem (not Windows mounted drives for best performance):
   ```
   cp -r /path/to/newfeatures-ios6 /home/your-user/ios6dev/
   ```
3. Verify Theos installation:
   ```
   ls /path/to/theos
   ```

## Building the Project

### Clean Build
```
cd /home/your-user/ios6dev/newfeatures-ios6
export THEOS=/path/to/theos
make clean
```

### Compile Only
```
export THEOS=/path/to/theos
make
```

### Create Debian Package
```
export THEOS=/path/to/theos
make package
```
Generated package will be in `./packages/` directory:
- `com.local.ios6modernfeatures_0.1.0-2+debug_iphoneos-arm.deb`

### Clean Everything
```
export THEOS=/path/to/theos
make clean
make distclean
```

## Module Structure
- **Tweak** (`Tweak.x`) - Main entry point, hooks SpringBoard
- **Modules** - Individual feature implementations:
  - `BaseModule.h/m` - Abstract base class for all modules
  - `ModuleManager.h/m` - Manages module lifecycle and registration
  - `FlashlightModule.h/m` - LED torch control
  - `BluetoothModule.h/m` - Bluetooth toggle
  - `WiFiModule.h/m` - Wi-Fi toggle
  - `BatteryModule.h/m` - Battery level and state monitoring
  - `ControlCenterModule.h/m` - iOS 7-style Control Center
  - `TestModule.h/m` - Infrastructure verification
- **Preferences** - Settings.app integration:
  - `IOS6ModernFeaturesPrefsListController.h/m` - Main settings view
  - `Resources/` - Localized strings and images
  - `entry.plist` - PreferenceLoader entry

## Architecture Notes
- Uses lazy initialization via ModuleManager to avoid +load issues
- Modules register themselves with ModuleManager on demand
- Preferences stored in `/var/mobile/Library/Preferences/com.local.ios6modernfeatures.plist`
- Modules communicate via `IOS6ModernFeaturesModuleChanged` notifications
- Control Center uses gesture recognition on UIWindow to detect swipe up
- All UI rendering follows iOS 6 skeuomorphic design principles

## Dependencies
- Frameworks: Foundation, UIKit, CoreGraphics, AVFoundation
- Private Frameworks: SpringBoardServices, MobileWiFi, BluetoothManager
- Libraries: substrate

## Verification
After successful build, verify:
1. Binary is ARMv7: `file ./obj/debug/armv7/IOS6ModernFeatures.dylib`
2. Minimum iOS version: `otool -l ./obj/debug/armv7/IOS6ModernFeatures.dylib | grep LC_VERSION_MIN_IPHONEOS`
3. Package contains all modules: Inspect Contents of .deb file