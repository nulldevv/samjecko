# Local build (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply an SDK you are
entitled to use: 9.3 for classic armv7 or 16.5 for rootless arm64.

Before running `make clean package FINALPACKAGE=1`, reproduce the dependency
preparation in `.github/workflows/build.yml`: extract Mbed TLS **3.6.7** into
`vendor/mbedtls`, rename its original configuration to
`mbedtls_config_default.h`, and install `vendor/mbedtls_config_ios6.h` as
`vendor/mbedtls/include/mbedtls/mbedtls_config.h`. Download public CA roots to
`Resources/cacert.pem` and collect the license texts as shown in the workflow.
PSTCollectionView source and its original MIT license are already included.

Install Pillow, DejaVu fonts and `rsvg-convert`, then run:

```sh
python3 tools/gen_assets.py Resources
python3 tools/check_icon_corners.py Resources
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Review the workflow's SDK preparation for your toolchain. For rootless builds,
clean first and pass `THEOS_PACKAGE_SCHEME=rootless` to make. Forgejo Actions
is disabled; the historical GitHub workflow is a reference, not an active build.
This source migration did not rebuild or device-test Twitcher.

The OAuth client IDs in TWConfig.h are public application identifiers, not user
tokens or passwords. Personal device configuration, login sessions, compiled
packages and SDKs are not included in the public snapshot. Original code uses
MIT; dependency licenses and third-party notices remain applicable.
