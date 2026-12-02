# ATVRemote (iOS 6)

Android TV, Google TV, and Smart TV remote controller for iOS 5.0 - 10.3 (armv7).

## Features
- **D-Pad Directional Controller**: Up, Down, Left, Right, OK / Enter.
- **Touchpad Mouse Mode**: Smooth trackpad surface with finger pan gestures and tap-to-click.
- **Keyboard Entry**: Direct on-screen keyboard text input popup sent directly to TV.
- **Media & Volume**: Play/Pause, Rewind, Fast Forward, Volume Up, Volume Down, Mute.
- **Power & System**: Power toggle, Home, Back, Menu.
- **Protocols**: ADB TCP keyevents (port 5555) or HTTP REST API bridge (port 8000).

## Building
```bash
export THEOS=~/ios6dev/theos
make package FINALPACKAGE=1
```

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
