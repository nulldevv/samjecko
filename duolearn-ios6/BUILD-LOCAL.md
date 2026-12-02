# Local build (Linux / WSL)

Install Theos, a compatible iOS cross-toolchain and an iOS 9.3 SDK you are
entitled to use. Set THEOS to its installation path.

Fetch the complete Mbed TLS **3.6.7** release into `vendor/mbedtls`, retaining
its LICENSE and notices. Rename its `include/mbedtls/mbedtls_config.h` to
`mbedtls_config_default.h`, then copy `vendor/mbedtls_config_ios6.h` into the
original configuration path. The publication's Makefile compiles Mbed TLS and
the supplied platform glue instead of linking the local precompiled archive.

Download the public Mozilla CA roots from `https://curl.se/ca/cacert.pem` to
`Resources/cacert.pem`. Icons and launch images are included; Pillow-based
generation tools are in `generate_assets.py` and `tools/gen_assets.py`.
Run `make clean package FINALPACKAGE=1` for the armv7 package.

SDKs, compiled packages, downloaded TLS headers and the precompiled archive are
excluded. Keep dependency license texts when distributing builds. This source
migration did not rebuild or device-test DuoLearn.
