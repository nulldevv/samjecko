# Building OGrind Locally (Theos on Linux / WSL)

## Prerequisites

- WSL2 / Linux with Theos (`$HOME/ios6dev/theos`)
- iPhoneOS 9.3 SDK (`iPhoneOS9.3.sdk`) patched for iOS 5.0 (`MinimumOSVersion = 5.0`)
- Python 3 + Pillow (`PIL`) for generating icons and launch images
- `ldid`, `dpkg-deb`, `rsync`

## Build & Package

From Windows/WSL, run the repository build helper:

```bash
./build_app.sh opengrind-ios6
```

Or manually inside a staged Linux directory (`$HOME/ios6dev/...`):

```bash
python3 tools/gen_assets.py Resources
python3 tools/check_icon_corners.py Resources
make clean
make package FINALPACKAGE=1 THEOS_PLATFORM_DEB_COMPRESSION_TYPE=gzip
```

## Notes for iOS 5.0 Linking

The `Makefile` rewrites `libobjc.A.tbd` inside the temporary build directory to export `_OBJC_CLASS_$_NSObject`, links `-Wl,-U,'_OBJC_CLASS_$_NSObject'`, and retargets `CFNetwork.framework/CFNetwork` to `Foundation` when targeting iOS 5.0.
