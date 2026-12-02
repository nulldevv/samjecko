# Local build (Linux / WSL)

Install Theos, an iOS cross-toolchain and an iOS 9.3 SDK you are entitled to
use. Set THEOS to its installation directory; the target is armv7 iOS 5.

Fetch Mbed TLS **3.6.7** into `vendor/mbedtls`, retaining its LICENSE and notices.
Rename `include/mbedtls/mbedtls_config.h` to `mbedtls_config_default.h`, then
copy `vendor/mbedtls_config_ios6.h` into the original configuration path.
The publication's Makefile compiles TLS and supplied platform glue from source
instead of linking the local precompiled archive.

Download public Mozilla CA roots from `https://curl.se/ca/cacert.pem` to
`Resources/cacert.pem`. Install Pillow and run:

```sh
python3 tools/gen_assets.py Resources
python3 tools/check_icon_corners.py Resources
make clean package FINALPACKAGE=1
```

SDKs, compiled packages, downloaded dependency headers, the precompiled TLS
archive and account sessions are excluded. Preserve dependency license texts
in distributed builds. This migration did not rebuild or device-test Redditor,
or verify current Reddit and third-party instance availability.
