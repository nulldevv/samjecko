# Local build (Linux / WSL)

Install Theos, a compatible iOS cross-toolchain and an iOS SDK you are entitled
to use. The classic armv7 target uses SDK 9.3; the Makefile also defines an
arm64 rootless target using SDK 16.5.

Reproduce the dependency preparation in `.github/workflows/build.yml`: fetch
Mbed TLS **3.6.7**, rename its default configuration to
`mbedtls_config_default.h`, install `vendor/mbedtls_config_ios6.h`, fetch
libwebp **1.5.0**, and download public Mozilla CA roots. Collect the upstream
license texts as shown in the workflow. Install Pillow and generate artwork
with `python3 tools/make-assets.py`.

Set THEOS, review the workflow's SDK preparation, and run
`make clean package FINALPACKAGE=1`. Rootless builds require cleaning first
and adding `THEOS_PACKAGE_SCHEME=rootless`. Forgejo Actions is disabled;
historical GitHub workflows remain reference files.

Local credentials, compiled packages and the private historical account audit
are excluded. No downloaded video library is included. This migration did
not rebuild or device-test Vidbox, or verify current provider availability.
