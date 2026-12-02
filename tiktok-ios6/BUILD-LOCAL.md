# Local build (Linux / WSL)

Install Theos, a compatible iOS cross-toolchain and an SDK you are entitled to
use: 9.3 for classic armv7 or 16.5 for rootless arm64. Set THEOS accordingly.
Reproduce preparation from `.github/workflows/build.yml`: fetch Mbed TLS
**3.6.7**, rename its default configuration to `mbedtls_config_default.h`,
install the supplied `vendor/mbedtls_config_ios6.h`, fetch Mozilla CA roots,
and collect dependency licenses.

Generate artwork with `python3 tools/gen_assets.py Resources` (Pillow and
rsvg-convert), then run `python3 tools/check_icon_corners.py Resources`.
Review SDK preparation for your toolchain before
`make clean package FINALPACKAGE=1`. For rootless builds, clean first and add
`THEOS_PACKAGE_SCHEME=rootless`.

The Python helper is included under `pi/`; see pi/README.md for setup and
configuration. It is not deployed by this source migration. Preserve
LICENSES/f2-Apache-2.0.txt and the corresponding attribution when distributing
the helper. Its f2-derived signature section is not relicensed under MIT.

Forgejo Actions is disabled. Historical GitHub workflows remain references.
Local device configuration, account credentials and compiled packages are
excluded. This migration did not rebuild or device-test the app, or verify
the current availability of upstream APIs and media.
