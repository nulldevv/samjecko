# Local build (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply an SDK you are
entitled to use: the current Makefile defaults to 6.1 with deployment target
5.0; an explicit `TARGET=iphone:clang:9.3:5.0` selects SDK 9.3 instead.

Fetch Mbed TLS **3.6.7** into `vendor/mbedtls`, keeping its LICENSE and notices.
Rename its `include/mbedtls/mbedtls_config.h` to `mbedtls_config_default.h` and
copy `vendor/mbedtls_config_ios6.h` into the original configuration path.
The publication's Makefile builds the TLS library and existing platform glue
from source instead of depending on the local precompiled archive.

Download Mozilla's CA roots from `https://curl.se/ca/cacert.pem` to
`Resources/cacert.pem`. Install Pillow and run:

```sh
python3 tools/gen_assets.py Resources
python3 tools/check_icon_corners.py Resources
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Keep dependency license texts when redistributing packages. Historical GitHub
workflows are reference files; Forgejo Actions is disabled. The deploy helper
requires your device address as its first argument. SDKs, compiled packages,
downloaded dependency headers and the precompiled archive are excluded.
This migration did not rebuild or device-test the app, or verify live routing.
