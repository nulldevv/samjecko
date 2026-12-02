# Local build (Linux / WSL)

Install Theos, a compatible cross-toolchain and an iOS SDK you are entitled
to use: 9.3 for armv7 or 16.5 for rootless arm64. Set THEOS accordingly.

Reproduce dependency preparation from `.github/workflows/build.yml`: fetch
Mbed TLS **3.6.7**, rename its default configuration to
`mbedtls_config_default.h`, and install `vendor/mbedtls_config_ios6.h` in its
place. Fetch libwebp **1.5.0** and the Mozilla CA bundle. Keep the dependencies'
license texts as shown in the workflow. Icons and their source image are
included; `tools/make-icon.ps1` regenerates the icon sizes.

The downloaded `Resources/catalog.json` is deliberately excluded: its episode
descriptions are third-party content. `tools/generate_catalog.js` documents
catalog generation with Node.js. Supply a catalog you have permission to use
before building if you want the bundled offline catalog. No episode videos,
downloaded thumbnails or device screenshots are distributed in this snapshot.

Review the workflow's SDK preparation, then run
`make clean package FINALPACKAGE=1`. For rootless arm64 clean first and pass
`THEOS_PACKAGE_SCHEME=rootless`. Historical GitHub workflows are reference
files; Forgejo Actions is disabled. Local device configuration and compiled
packages are excluded. This migration did not rebuild or device-test the app,
or verify current video availability.
