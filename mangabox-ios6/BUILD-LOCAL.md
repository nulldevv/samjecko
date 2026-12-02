# Local build (Linux / WSL)

Install Theos, a compatible iOS cross-toolchain and an iOS 9.3 SDK you are
entitled to use. Set THEOS to its location; the Makefile targets armv7 iOS 5.

Fetch Mbed TLS **3.6.7** into `vendor/mbedtls`, retaining its LICENSE and notices.
Rename its `include/mbedtls/mbedtls_config.h` to `mbedtls_config_default.h`, then
copy `vendor/mbedtls_config_ios6.h` into the original configuration path.
The publication's Makefile compiles the library and supplied platform glue
from source instead of linking the local precompiled archive.

Download the public Mozilla CA roots from `https://curl.se/ca/cacert.pem` into
`Resources/cacert.pem`. Install Pillow and run:

```sh
python3 tools/gen_assets.py Resources
python3 tools/check_icon_corners.py Resources
make clean package FINALPACKAGE=1
```

SDKs, downloaded dependencies, precompiled libraries and app packages are
excluded. Keep the dependency license texts when distributing builds. This
migration did not rebuild or device-test MangaBox, or verify remote catalogs.
