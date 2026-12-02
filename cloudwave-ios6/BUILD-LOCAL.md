# Local build (Linux / WSL)

Install Theos, an iOS cross-toolchain and an iOS 9.3 SDK you are entitled to
use. Set THEOS to your Theos installation. The Makefile targets armv7 iOS 5.

Download the complete Mbed TLS **3.6.7** release into `vendor/mbedtls`, preserving
its LICENSE and notices. Rename `include/mbedtls/mbedtls_config.h` to
`mbedtls_config_default.h`, then copy `vendor/mbedtls_config_ios6.h` into its
place. The publication's Makefile compiles the library and supplied platform
glue from source instead of linking the local precompiled archive.

Download the public Mozilla CA bundle from `https://curl.se/ca/cacert.pem` to
`Resources/cacert.pem`. Install Pillow, then run:

```sh
python3 tools/gen_assets.py Resources
python3 tools/check_icon_corners.py Resources
make clean package FINALPACKAGE=1
```

Keep dependency license texts when distributing packages. SDKs, compiled
packages, the precompiled TLS archive and downloaded dependency headers are
not included in this source snapshot. This migration did not rebuild or
device-test CloudWave. Upstream SoundCloud API availability is not verified
by publishing the source; the source contains an application client ID, not
a user's login token.
