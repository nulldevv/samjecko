# Vidbox

Native unofficial client for vidbox.cx, with an iOS 6 interface. Universal armv7 application, deployment target iOS 5.0, package range iOS 5–10.

Implemented: movie and series catalogs, pagination, search, title details, genres, season/episode selection, local watchlist and history, resume positions, Czech/English interface, WebP artwork, native player and in-device HTTPS/HLS relay. No operator server is used.

Playback currently integrates the public Quasar/Theta (xpass) provider exposed by Vidbox. Its server-issued response envelope is decoded in the same way as its public web player; credentials and media URLs are not logged or published. Other embed providers are not claimed to work. Provider availability and supported media formats can vary. No Crate Key/cloud synchronization is implemented in this version.

Build the 32-bit package with Theos, iPhoneOS9.3.sdk, mbedTLS 3.6.7 and libwebp 1.5.0. Run `make package FINALPACKAGE=1`. Artwork generator: `tools/make-assets.py` (Pillow). Credentials belong only in ignored `tools/local.json`.

Verification is recorded separately after on-device tests. Compiling alone does not establish playback compatibility with every stream or every OS version.

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build or SDK 16.5 for rootless from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
