# Architecture Overview

## High-Level Structure

```
┌─────────────────────────────────────────────────────────────┐
│                    iOS 6 Modern Features                      │
│                    (Single .deb Package)                      │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  ┌──────────────────┐    ┌──────────────────────────────┐   │
│  │  SpringBoard     │    │  Settings.app                │   │
│  │  Process         │    │  Process                     │   │
│  │                  │    │                              │   │
│  │  ┌────────────┐  │    │  ┌────────────────────────┐ │   │
│  │  │ IOS6Modern │  │    │  │ IOS6ModernFeaturesPrefs│ │   │
│  │  │ Features   │  │    │  │ .bundle                │ │   │
│  │  │ .dylib     │  │    │  │                        │ │   │
│  │  │            │  │    │  │  - List Controller     │ │   │
│  │  │  - Module  │  │    │  │  - Module Cells        │ │   │
│  │  │    Manager │  │    │  │  - Resources/Plists    │ │   │
│  │  │  - Modules │  │    │  │  - Localization        │ │   │
│  │  │    (Flash- │  │    │  └────────────────────────┘ │   │
│  │  │     light, │  │    │                              │   │
│  │  │     Test)  │  │    │  ┌────────────────────────┐ │   │
│  │  └────────────┘  │    │  │ PreferenceLoader Entry │ │   │
│  │                  │    │  │ (IOS6ModernFeatures.plist)│   │
│  └──────────────────┘    │  └────────────────────────┘ │   │
│                          └──────────────────────────────┘   │
│                                                               │
└─────────────────────────────────────────────────────────────┘
```

## Component Details

### 1. Tweak (IOS6ModernFeatures.dylib)

**Injection Target**: `com.apple.springboard` (via Filter.plist)

**Entry Point**: `Tweak.x` → `%ctor` / `%dtor`

**Responsibilities**:
- Initialize ModuleManager on load
- Register all modules via `+load` methods
- Manage module lifecycle (activate/deactivate)
- Handle preference change notifications
- Clean shutdown on unload

**Key Classes**:
```
ModuleManager (singleton)
  └── Manages module registry
  └── Handles initialization/shutdown
  └── Persists enabled state via NSUserDefaults

BaseModule (abstract)
  └── identifier, displayName, enabled
  └── isSupportedOnDevice()
  └── activate(), deactivate()
  └── setEnabled:(BOOL) - persists to NSUserDefaults

FlashlightModule : BaseModule
  └── Uses AVCaptureDevice torch API
  └── Hardware compatibility check

TestModule : BaseModule
  └── Infrastructure verification
```

**Module Registration Pattern**:
```objc
+ (void)load {
    [[ModuleManager sharedInstance] registerModule:[[MyModule alloc] init]];
}
```
This runs automatically when the class is loaded, before `%ctor`.

### 2. PreferenceBundle (IOS6ModernFeaturesPrefs.bundle)

**Install Path**: `/Library/PreferenceBundles/IOS6ModernFeaturesPrefs.bundle/`

**Entry Point**: `IOS6ModernFeaturesPrefsListController` (PSListController subclass)

**Responsibilities**:
- Display settings UI in Settings.app
- Read/write module preferences to NSUserDefaults
- Show device compatibility status
- Post notifications for tweak to pick up changes
- Localization (EN/CS)

**Key Classes**:
```
IOS6ModernFeaturesPrefsListController : PSListController
  └── Loads Root.plist specifiers
  └── Dynamically adds module rows after static specifiers
  └── Handles module switch changes
  └── Posts IOS6ModernFeaturesModuleChanged notification

IOS6ModernFeaturesPrefsModuleCell : UITableViewCell
  └── Custom cell with UISwitch
  └── Shows "Not Supported" for incompatible devices
  └── Disables interaction for unsupported modules
```

**Preference Keys**:
- `GlobalEnabled` (Bool) - Master toggle
- `ModuleEnabled_<identifier>` (Bool) - Per-module toggle

### 3. PreferenceLoader Entry

**File**: `Resources/entry.plist` → staged to `/Library/PreferenceLoader/Preferences/IOS6ModernFeatures.plist`

**Structure**:
```xml
<dict>
    <key>entry</key>
    <dict>
        <key>bundle</key><string>IOS6ModernFeaturesPrefs</string>
        <key>cell</key><string>PSLinkCell</string>
        <key>detail</key><string>IOS6ModernFeaturesPrefsListController</string>
        <key>icon</key><string>IOS6ModernFeaturesPrefs.png</string>
        <key>label</key><string>iOS 6 Modern Features</string>
    </dict>
</dict>
```

### 4. MobileSubstrate Filter

**File**: `IOS6ModernFeatures.plist` → staged to `/Library/MobileSubstrate/DynamicLibraries/IOS6ModernFeatures.plist`

```xml
{
    Filter = {
        Bundles = ("com.apple.springboard");
    };
}
```

Ensures tweak only loads in SpringBoard process.

---

## Data Flow

### Module Activation Flow
```
1. Tweak %ctor fires
   ↓
2. ModuleManager.sharedInstance.initialize()
   ↓
3. For each registered module:
   - Check isEnabled (NSUserDefaults)
   - Check isSupportedOnDevice()
   - If both true: module.activate()
   ↓
4. Module performs hooks/setup
```

### Settings Change Flow
```
1. User toggles switch in Settings.app
   ↓
2. IOS6ModernFeaturesPrefsModuleCell sends action
   ↓
3. IOS6ModernFeaturesPrefsListController.moduleSwitchChanged:
   - Updates NSUserDefaults
   - Posts IOS6ModernFeaturesModuleChanged notification
   ↓
4. Tweak (if running) receives notification
   - ModuleManager finds module
   - Calls activate() or deactivate()
```

### Persistence
- **NSUserDefaults** (standardUserDefaults) used for all preferences
- Keys: `GlobalEnabled`, `ModuleEnabled_<identifier>`
- Synchronized immediately on change
- Survives respring, reboot, package upgrade

---

## Build System

### Makefile Targets

| Target | Type | Output |
|--------|------|--------|
| `IOS6ModernFeatures` | tweak | `/Library/MobileSubstrate/DynamicLibraries/IOS6ModernFeatures.dylib` + `.plist` |
| `IOS6ModernFeaturesPrefs` | bundle | `/Library/PreferenceBundles/IOS6ModernFeaturesPrefs.bundle/` |

### Key Variables
```makefile
TARGET = iphone:clang:6.1:6.0
ARCHS = armv7
THEOS_PACKAGE_SCHEME =           # Rootful layout
THEOS_PLATFORM_DEB_COMPRESSION_TYPE = lzma
```

### Staging Commands
```makefile
internal-stage::
    # PreferenceLoader entry
    cp Resources/entry.plist .../Library/PreferenceLoader/Preferences/IOS6ModernFeatures.plist
    # PreferenceBundle resources
    cp -R Preferences/Resources/* .../Library/PreferenceBundles/IOS6ModernFeaturesPrefs.bundle/
```

### Package Metadata
- `control` file → `DEBIAN/control`
- Version from `PACKAGE_VERSION` and `control`
- Architecture: `iphoneos-arm`
- Dependencies: `mobilesubstrate, preferenceloader`

---

## Adding a New Module

### 1. Create Module Files
```
Modules/NewFeatureModule.h
Modules/NewFeatureModule.m
```

### 2. Implement Module
```objc
// .h
#import "BaseModule.h"
@interface NewFeatureModule : BaseModule
@end

// .m
#import "NewFeatureModule.h"
@implementation NewFeatureModule

+ (void)load {
    [[ModuleManager sharedInstance] registerModule:[[NewFeatureModule alloc] init]];
}

- (instancetype)init {
    self = [super initWithIdentifier:@"newfeature" displayName:@"New Feature"];
    if (self) {
        // Set default enabled state if needed
        if ([[NSUserDefaults standardUserDefaults] objectForKey:@"ModuleEnabled_newfeature"] == nil) {
            [self setEnabled:YES];
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    // Check hardware/API availability
    return YES;
}

- (void)activate {
    // Install hooks, start daemons, etc.
    NSLog(@"[IOS6ModernFeatures] NewFeatureModule ACTIVATED");
}

- (void)deactivate {
    // Remove hooks, stop daemons, cleanup
    NSLog(@"[IOS6ModernFeatures] NewFeatureModule DEACTIVATED");
}

@end
```

### 3. Update Makefile
Add to `IOS6ModernFeatures_FILES`:
```makefile
IOS6ModernFeatures_FILES = \
    ... \
    Modules/NewFeatureModule.m
```

### 4. Update Preferences List Controller
In `IOS6ModernFeaturesPrefsListController.m`:
```objc
self.moduleIdentifiers = @[@"flashlight", @"test", @"newfeature"];
self.moduleDisplayNames = @{
    @"flashlight": NSLocalizedString(@"Flashlight", @"..."),
    @"test": NSLocalizedString(@"Test Module", @"..."),
    @"newfeature": NSLocalizedString(@"New Feature", @"..."),
};
```

### 5. Add Localization
Add to `en.lproj/Root.strings` and `cs.lproj/Root.strings`:
```
"New Feature" = "New Feature";  // EN
"New Feature" = "Nová funkce";  // CS
```

### 6. Build & Test
```powershell
.\scripts\build.ps1
.\scripts\package.ps1
.\scripts\deploy.ps1 -Respring
```

---

## Design Principles

1. **Modularity**: Each feature is independent, can be enabled/disabled
2. **Safety**: `isSupportedOnDevice()` prevents crashes on incompatible hardware
3. **Persistence**: All settings in NSUserDefaults, survive respring/reboot
4. **iOS 6 Native**: Uses only APIs available in iOS 6 SDK
5. **No ARC**: `-fno-objc-arc` for compatibility with iOS 6 runtime
6. **Minimal Injection**: Only SpringBoard; no unnecessary process injection
7. **Graceful Degradation**: Unsupported features hidden/disabled, not crashing
8. **Single Package**: One `.deb` contains everything (tweak, bundle, resources)

---

## Security Considerations

- No private data collection
- No network communication (currently)
- Preferences stored locally in NSUserDefaults
- Flashlight uses only public AVFoundation API
- Module activation requires explicit user toggle
- Global toggle can disable all functionality instantly

---

## Future Architecture Extensions

### Root Daemon (for advanced features)
When features require background operation (network stats, location, automation):
- Separate `legacyplusd` daemon binary
- IPC via Mach messages or Unix domain sockets
- Launchd plist for auto-start
- Communicates with tweak and preferences

### Companion App
For complex UI (Files Manager, Password Vault):
- Separate `IOS6ModernFeatures.app` bundle
- Shared library for crypto/data model
- URL scheme for inter-app communication

### Network Compatibility Layer
- Updated CA bundle
- TLS proxy helper
- Companion server for modern HTTPS

---

*Architecture documented as of v0.1.0. Update with each major change.*