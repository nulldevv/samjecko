# Local build (Linux / WSL)

Install Theos, a compatible cross-toolchain and an SDK you are entitled to use:
9.3 for classic armv7 or 16.5 for rootless arm64. Set THEOS accordingly.

Fetch Mbed TLS **3.6.7** into `vendor/mbedtls` using the preparation documented
in `.github/workflows/build.yml`. Rename its original configuration to
`mbedtls_config_default.h` and install `vendor/mbedtls_config_ios6.h` in its
place. The publication's Makefile compiles the TLS library and existing
platform glue from source instead of linking the local precompiled archive.

Download the public Mozilla CA roots from `https://curl.se/ca/cacert.pem` to
`Resources/cacert.pem`. Install Pillow and the fonts required by the icon
generator. Run `python3 tools/gen_assets.py Resources`, then
`python3 tools/check_icon_corners.py Resources`. Review the workflow's SDK
preparation before `make clean package FINALPACKAGE=1`. For rootless builds,
clean first and add `THEOS_PACKAGE_SCHEME=rootless`.

The bundled Nayuki QR generator retains its full MIT notice in its source
headers. Preserve upstream TLS and CA license texts when distributing builds.
Forgejo Actions is disabled; historical workflows remain reference files.
Downloaded headers, the precompiled archive, compiled packages and local
device settings are excluded. Demo nodes are fixtures, not exported sessions.
This migration did not rebuild, device-test or validate VPN functionality.
