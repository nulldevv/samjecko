# Changelog

## v0.1.0 (Initial Release)
- Initial modular tweak architecture with lazy-loaded modules
- TestModule infrastructure verification
- FlashlightModule (LED torch with hardware detection)
- WiFiModule (framework reference - unsupported on iOS 6.1.3)
- BluetoothModule (Bluetooth toggle via private framework)
- PreferenceBundle with settings UI and EN/CS localization
- Basic build/package scripts (.deb creation)
- SpringBoard stability fixes (safe mode resolved)

## v0.1.1
- Added ControlCenterModule with iOS 6 skeuomorphic design
- Gesture-based activation (swipe up from bottom edge)
- Brightness slider control
- Toggle switches for Flashlight, Bluetooth, Wi-Fi
- Additional controls: Do Not Disturb, Airplane Mode, Rotation Lock
- Settings integration for enabling/disabling Control Center
- Optimized module activation/deactivation lifecycle

## v0.1.2
- Added BatteryModule for battery level and state monitoring
- Uses UIDevice battery monitoring APIs (available since iOS 3.0)
- Displays battery percentage and charging state in Control Center
- Includes low power mode indicator when battery level < 20%
- Proper start/stop of battery monitoring in activation/deactivation
- Settings integration for enabling/disabling Battery module

## v0.1.3
- Added KeyboardModule for enhanced text input capabilities
- Provides foundation for improved autocapitalization
- Prepares framework for advanced keyboard enhancements
- Settings integration for enabling/disabling Keyboard module

## v0.1.4
- Added TextHandlingModule for enhanced text manipulation capabilities
- Provides foundation for improved text selection and editing
- Prepares framework for advanced text handling features
- Settings integration for enabling/disabling Text Handling module

## v0.1.5
- Added CameraModule for camera hardware detection and enhancement foundation
- Uses AVCaptureDevice to check camera availability
- Settings integration for enabling/disabling Camera module
- Preparation for future camera enhancements (zoom, filters, etc.)