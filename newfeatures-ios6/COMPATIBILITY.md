# Compatibility Matrix

## Supported Devices

| Device | Model | iOS 6 Support | ARMv7 | LED Flash | Cellular | Bluetooth 4.0 | Notes |
|--------|-------|---------------|-------|-----------|----------|---------------|-------|
| iPhone 3GS | iPhone2,1 | 6.0-6.1.6 | ✅ | ❌ | ✅ | ❌ | No LED, no BT4 |
| iPhone 4 | iPhone3,1/3,2/3,3 | 6.0-6.1.6 | ✅ | ✅ | ✅ | ❌ | LED yes, BT 2.1 |
| iPhone 4S | iPhone4,1 | 6.0-6.1.6 | ✅ | ✅ | ✅ | ✅ | Full support |
| iPhone 5 | iPhone5,1/5,2 | 6.0-6.1.4 | ✅ | ✅ | ✅ | ✅ | LTE, 4" screen |
| iPad 2 | iPad2,1/2,2/2,3/2,4 | 6.0-6.1.6 | ✅ | ❌ | WiFi+Cell | ✅ (2,4) | No LED |
| iPad 3 | iPad3,1/3,2/3,3 | 6.0-6.1.6 | ✅ | ❌ | WiFi+Cell | ✅ | Retina, no LED |
| iPad 4 | iPad3,4/3,5/3,6 | 6.0-6.1.6 | ✅ | ❌ | WiFi+Cell | ✅ | Lightning, no LED |
| iPad Mini 1 | iPad2,5/2,6/2,7 | 6.0-6.1.6 | ✅ | ❌ | WiFi+Cell | ✅ | No LED |
| iPod Touch 4G | iPod4,1 | 6.0-6.1.6 | ✅ | ❌ | ❌ | ❌ | No cellular, no LED |
| iPod Touch 5G | iPod5,1 | 6.0-6.1.6 | ✅ | ❌ | ❌ | ✅ | No cellular, no LED |

## Feature Compatibility by Device

### Flashlight Module
| Device | Supported | Notes |
|--------|-----------|-------|
| iPhone 4/4S/5 | ✅ | Has LED flash |
| iPad (all) | ❌ | No LED flash |
| iPod Touch (all) | ❌ | No LED flash |
| iPhone 3GS | ❌ | No LED flash |

### Cellular Features (Per-App Data, Stats, Low Data Mode)
| Device | Supported | Notes |
|--------|-----------|-------|
| iPhone 3GS/4/4S/5 | ✅ | Has cellular radio |
| iPad WiFi+Cellular | ✅ | Has cellular radio |
| iPad WiFi-only | ❌ | No cellular hardware |
| iPod Touch | ❌ | No cellular hardware |

### Bluetooth 4.0 Features (AirDrop-like, Wi-Fi Sharing, Handoff-like)
| Device | Supported | Notes |
|--------|-----------|-------|
| iPhone 4S/5 | ✅ | BT 4.0 |
| iPad 2,4 / 3 / 4 / Mini 1 | ✅ | BT 4.0 (cellular models) |
| iPad 2,1-2,3 | ❌ | BT 2.1 only |
| iPhone 4/3GS | ❌ | BT 2.1 only |
| iPod Touch 5G | ✅ | BT 4.0 |

### Wi-Fi Features
| Device | Supported | Notes |
|--------|-----------|-------|
| All iOS 6 devices | ✅ | All have Wi-Fi |

### GPS/Location Features
| Device | Supported | Notes |
|--------|-----------|-------|
| iPhone (all) | ✅ | GPS + cell triangulation |
| iPad WiFi+Cellular | ✅ | GPS + cell triangulation |
| iPad WiFi-only | 🟡 | Wi-Fi triangulation only |
| iPod Touch | 🟡 | Wi-Fi triangulation only |

## iOS Version Compatibility

| iOS Version | Supported | Notes |
|-------------|-----------|-------|
| 6.0 | ✅ | Minimum deployment target |
| 6.0.1 | ✅ | |
| 6.0.2 | ✅ | iPhone 5 only |
| 6.1 | ✅ | Primary test target |
| 6.1.1 | ✅ | |
| 6.1.2 | ✅ | |
| 6.1.3 | ✅ | |
| 6.1.4 | ✅ | iPhone 5 only |
| 6.1.5 | ✅ | iPod Touch 4G only |
| 6.1.6 | ✅ | iPhone 3GS / iPod Touch 4G only |

## Jailbreak Compatibility

| Jailbreak Type | Compatible | Notes |
|----------------|------------|-------|
| Rootful (traditional) | ✅ | Primary target |
| Rootless (modern) | ❌ | Not tested, likely incompatible |
| Semi-untethered | ✅ | Works if Substrate loads |
| Semi-tethered | ✅ | Works if Substrate loads |

## Dependency Requirements

| Dependency | Minimum Version | Source |
|------------|-----------------|--------|
| Cydia Substrate / MobileSubstrate | 0.9.5000+ | Cydia |
| PreferenceLoader | 2.2.6+ | Cydia |
| Darwin CC Tools (ldid) | Included in Theos | Theos |

## Known Incompatibilities

- **Safe Mode**: All tweaks disabled, modules won't load
- **Conflicting SpringBoard tweaks**: May cause crashes if hooking same methods
- **Low Memory Devices** (256MB RAM: iPhone 3GS, iPad 2, iPod Touch 4G): Daemon memory usage must be minimal
- **iOS 6.0-6.0.1**: Some private APIs may differ from 6.1
- **Veency Touch Input on iOS 6**: Veency 0.9.3500 lacks GSEvent touch synthesis functions (`GSEventCreateTouchEvent`, `_GSCreateSyntheticTouchEvent`) for VNC pointer events (button 1). Home button (3) and Power button (2) work via separate code path. Keyboard injection works via `_GSCreateSyntheticKeyEvent`. Veency declares dependency on `jp.ashikase.mousesupport` but **does not call** MouseSupport's `sendCustomMouseEvent:` or `handleMouseEventAtPoint:buttons:` methods (verified: no method name strings in Veency binary). MouseSupport loads and initializes but receives no VNC events. VNC automation CANNOT perform taps/swipes. Verified via binary string analysis, syslog monitoring, and live testing with corrected ios6-ui.py. Screenshots and Home/Power buttons work; touch input does not.

## Testing Matrix

| Test Scenario | iPhone 4S | iPhone 5 | iPad 2,2 | iPad 3 | iPod Touch 5G |
|---------------|-----------|----------|----------|--------|---------------|
| Cold Boot | | | | | |
| Respring | | | | | |
| Safe Mode Entry/Exit | | | | | |
| Low Memory Kill | | | | | |
| Airplane Mode Toggle | | | | | |
| WiFi → Cellular Transition | | | | | |
| Lock/Unlock Cycle | | | | | |
| Incoming Call | | | | | |
| Outgoing Call | | | | | |
| SMS Receive/Send | | | | | |
| USB Connect/Disconnect | | | | | |
| Long Standby (24h) | | | | | |
| Battery Drain Test | | | | | |
| With Other Substrate Tweaks | | | | | |

**Legend**: ⬜ Not tested | 🟢 Passed | 🔴 Failed | 🟡 Partial

## Primary Test Device

- **iPad 2,2** (iPad 2 WiFi+Cellular)
- iOS 6.x
- IP: device.example.invalid
- SSH: root with key authentication
- Cydia Substrate: 0.9.7101
- PreferenceLoader: 2.2.6

---

*Update this matrix after each device test session.*