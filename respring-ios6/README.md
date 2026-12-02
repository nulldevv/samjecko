# Respring for iOS

Instantaneous, simple Respring application and CLI tool for classic and modern jailbroken iOS devices (iOS 5.0 - 16.x).

## Features
- **One-Tap Respring**: Tap from homescreen to instantly respring SpringBoard with smooth transition.
- **CLI Utility**: Comes with `/usr/bin/respring` command line tool for SSH and terminal scripts.
- **URL Scheme**: Supports `respring://` to trigger a respring from Safari or shortcuts.
- **Universal Architecture**: Built for both armv7 (iOS 5.0–10.3) and arm64 rootless (iOS 14.0–16.x).
- **Clean Fallback**: Uses `sysctl` process table lookup + signals + system fallback for 100% reliable restart.

## Building
Requires [Theos](https://theos.dev):
```bash
# Build iOS 5.0 - 10.3 armv7 package
make package FINALPACKAGE=1

# Build iOS 14.0+ arm64 rootless package
make package THEOS_PACKAGE_SCHEME=rootless FINALPACKAGE=1
```

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build or SDK 16.5 for rootless from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.
