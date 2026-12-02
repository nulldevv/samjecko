# Local build (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply an SDK you are
entitled to use: 9.3 for armv7 or 16.5 for rootless arm64. Set THEOS accordingly.

Before `make clean package FINALPACKAGE=1`, follow dependency preparation in
`.github/workflows/build.yml`: fetch Mbed TLS 3.6.7 into `vendor/mbedtls`, rename
its original configuration to `mbedtls_config_default.h`, and install the
supplied `vendor/mbedtls_config_ios6.h` in its place. Fetch libwebp at the
workflow's LIBWEBP_VERSION into `vendor/libwebp`. Download the Mozilla CA bundle
to `Resources/cacert.pem` and collect dependency license texts as in the
workflow, including `vendor/PSTCollectionView/LICENSE` in `Resources/licenses`.

Install Pillow, DejaVu fonts and rsvg-convert, then run
`python3 tools/gen_assets.py Resources` and
`python3 tools/check_icon_corners.py Resources`. Review the workflow's SDK
preparation for your toolchain. For arm64, clean first and pass
`THEOS_PACKAGE_SCHEME=rootless` to make.

PSTCollectionView is included with its original MIT license. Downloaded
dependencies retain the terms described in THIRD-PARTY-NOTICES.md.
Personal device configuration, compiled packages and login sessions are not
included. Forgejo Actions is disabled; the historical workflow is a reference.
This source migration did not rebuild or device-test Kicker.
