# Local build (Linux / WSL)

ReVine is a tweak, not a redistributed copy of the original Vine application.
Supply your own compatible Vine installation separately. The source contains
the tweak, localization and an authentication mock test harness.

Install Theos, a compatible iOS cross-toolchain and an iOS 9.3 SDK you are
entitled to use. Set THEOS accordingly. Follow dependency preparation in
`.github/workflows/build.yml`: fetch Mbed TLS **3.6.7**, rename its original
configuration to `mbedtls_config_default.h`, and install the supplied
`vendor/mbedtls_config_ios6.h` in its place.

Download Mozilla CA roots to
`layout/Library/Application Support/Revine/cacert.pem` and collect license
texts under the adjacent `licenses` directory as in the workflow. Review the
SDK preparation for your toolchain, then run
`make clean package FINALPACKAGE=1`. The Makefile targets armv7 iOS 6.

The mock tests live in `tools/tests/RVAuthTests.m`. Historical workflow files
are build references; Forgejo Actions is disabled. Original IPA files, account
credentials, local device configuration, packages and personal account test
records are excluded. This migration did not rebuild or device-test the tweak.
