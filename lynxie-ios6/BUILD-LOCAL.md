# Local build (Linux / WSL)

Install Theos and an iOS cross-toolchain with an SDK you are entitled to use.
The Makefile defaults to SDK 6.1, armv7, deployment target 5.0. Set THEOS to
your installation directory.

Fetch the complete Mbed TLS **3.6.7** release into `vendor/mbedtls`, retaining
its LICENSE and notices. Rename `include/mbedtls/mbedtls_config.h` to
`mbedtls_config_default.h` and copy `vendor/mbedtls_config_ios6.h` into its place.
The publication compiles TLS with the supplied platform glue from source
instead of linking the local precompiled archive.

Download the public Mozilla CA roots from `https://curl.se/ca/cacert.pem` to
`Resources/cacert.pem`. Install Pillow, then run
`python3 tools/gen_assets.py Resources` and `make clean package FINALPACKAGE=1`.

The optional build/deploy helper needs the device IP as its first argument;
the Python device test needs IOS_TEST_DEVICE set to your SSH user@host.
These helpers install or interact with the application; inspect before running.
Personal screenshots, compiled packages, downloaded TLS headers and the
precompiled archive are excluded. Preserve dependency license texts when
distributing builds. This migration did not rebuild or device-test Lynxie.
