# Features Overview

Based on the deep-research-report.md analysis, this document tracks the implementation status of each feature.

## Status Legend

- 🟢 **Done** - Implemented, built, tested on device
- 🟡 **Built** - Compiles and packages, not yet tested on device
- 🔵 **In Progress** - Currently being developed
- ⚪ **Planned** - Designed, not yet started
- 🔴 **Not Feasible** - Hardware/software limitations prevent implementation
- ⚠️ **Limited** - Partial implementation with known constraints

---

## Core Infrastructure

| Feature | Status | Notes |
|---------|--------|-------|
| Modular Architecture | 🟢 | ModuleManager, BaseModule, +load registration |
| PreferenceLoader Integration | 🟢 | Settings.app entry, bundle, localization |
| Preference Bundle | 🟢 | PSListController, custom module cells |
| Localization (EN/CS) | 🟢 | Root.strings for both languages |
| Build System | 🟢 | Theos multi-target (tweak + bundle) |
| Staging Build (WSL) | 🟢 | Avoids Windows filesystem permission issues |

---

## Implemented Modules

### Flashlight (Svítilna)
| Aspect | Status | Details |
|--------|--------|---------|
| LED Torch Toggle | 🟡 | Uses AVCaptureDevice torch API |
| Device Compatibility Check | 🟢 | Checks `hasTorch` and `isTorchAvailable` |
| Settings Toggle | 🟢 | Enable/disable in Settings |
| Activation/Deactivation | 🟢 | Proper lifecycle management |
| **Hardware Requirement** | ⚠️ | Only devices with LED flash (iPhone 4+, iPad not supported) |

### Wi-Fi Toggle (Wi-Fi)
| Aspect | Status | Details |
|--------|--------|---------|
| Wi-Fi On/Off Toggle | 🟡 | Uses MobileWiFi.framework WiFiManagerClient |
| Device Compatibility Check | 🟢 | Checks for WiFiManagerClient class |
| Settings Toggle | 🟢 | Enable/disable in Settings |
| Activation/Deactivation | 🟢 | Proper lifecycle management |
| **Implementation** | ⚠️ | Runtime KVC on private framework (may need adjustment on device) |

### Bluetooth Toggle (Bluetooth)
| Aspect | Status | Details |
|--------|--------|---------|
| Bluetooth On/Off Toggle | 🟡 | Uses BluetoothManager.framework |
| Device Compatibility Check | 🟢 | Checks for BluetoothManager class |
| Settings Toggle | 🟢 | Enable/disable in Settings |
| Activation/Deactivation | 🟢 | Proper lifecycle management |
| **Implementation** | ⚠️ | Runtime KVC on private framework (may need adjustment on device) |

### Test Module (Testovací modul)
| Aspect | Status | Details |
|--------|--------|---------|
| Infrastructure Verification | 🟡 | Logs activation to verify module system works |
| Settings Toggle | 🟢 | Enable/disable in Settings |
| Default Enabled | 🟢 | Enabled by default for testing |

### Control Center (Řídicí centrum)
| Aspect | Status | Details |
|--------|--------|---------|
| Gesture Activation | 🟡 | Swipe up from bottom edge |
| Brightness Control | 🟡 | Slider adjusting screen brightness |
| Flashlight Toggle | 🟡 | Controls LED torch |
| Bluetooth Toggle | 🟡 | Controls Bluetooth radio |
| Wi-Fi Toggle | 🟡 | Controls Wi-Fi radio |
| Do Not Disturb Toggle | 🟡 | Placeholder for DND control |
| Airplane Mode Toggle | 🟡 | Placeholder for airplane mode |
| Rotation Lock Toggle | 🟡 | Placeholder for rotation lock |
| Skeuomorphic UI | 🟡 | iOS 6-style linen texture and buttons |
| Settings Integration | 🟢 | Enable/disable module in Settings |
| **Battery Integration** | 🟡 | Shows battery level/state when Battery module is enabled |

### Battery Module (Baterie)
| Aspect | Status | Details |
|--------|--------|---------|
| Battery Level Monitoring | 🟡 | Uses UIDevice batteryLevel property |
| Battery State Monitoring | 🟡 | Tracks charging/unplugged/full states |
| Low Power Mode Indicator | 🟡 | Shows when battery is low (< 20%) |
| Settings Toggle | 🟢 | Enable/disable in Settings |
| Activation/Deactivation | 🟢 | Proper lifecycle with monitoring start/stop |
| **Implementation** | 🟢 | Uses UIDevice battery monitoring (available since iOS 3.0) |

### Keyboard Module (Klávesnice)
| Aspect | Status | Details |
|--------|--------|---------|
| Enhanced Autocapitalization | 🟡 | Improved automatic capitalization for sentences |
| Quick Access Numbers/Symbols | 🔵 | Proposed: Long-press keys for alternate characters |
| Multilingual Support | 🔵 | Planned: Better diacritical character access |
| Settings Toggle | 🟢 | Enable/disable in Settings |
| Activation/Deactivation | 🟢 | Proper lifecycle management |
| **Implementation** | 🟡 | Foundation for future keyboard enhancements |

### Text Handling Module (Práce s textem)
| Aspect | Status | Details |
|--------|--------|---------|
| Enhanced Text Selection | 🟡 | Improved text selection handles |
| Better Copy/Paste Functionality | 🔵 | Proposed: Clipboard history and formatting |
| Quick Text Replacement | 🔵 | Planned: Snippets and autocomplete |
| Settings Toggle | 🟢 | Enable/disable in Settings |
| Activation/Deactivation | 🟢 | Proper lifecycle management |
| **Implementation** | 🟡 | Foundation for future text handling enhancements |

### Camera Module (Fotoaparát)
| Aspect | Status | Details |
|--------|--------|---------|
| Camera Availability Check | 🟡 | Uses AVCaptureDevice to detect camera hardware |
| Settings Toggle | 🟢 | Enable/disable in Settings |
| Activation/Deactivation | 🟢 | Proper lifecycle management |
| **Implementation** | 🟡 | Foundation for camera enhancements |
| **Hardware Requirement** | ⚠️ | Only devices with camera (iPhone 2G+, iPad 2+, iPod touch 4G+) |

---

## Research Document Features (Planned)

- Battery and power management (now implemented as Battery module)
- Practical keyboard functions (partially implemented as Keyboard module)
- Text handling features (partially implemented as Text Handling module)
- Camera and photo functions (partially implemented as Camera module)
- Privacy and permissions
- File management
- Additional useful modern features