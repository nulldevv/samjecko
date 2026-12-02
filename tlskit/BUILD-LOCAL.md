# Integrating TLSkit

Obtain an iOS cross-toolchain and SDK you are entitled to use. Fetch the complete
Mbed TLS **3.6.7** release into `vendor/mbedtls` and retain its LICENSE/notices.
Rename `include/mbedtls/mbedtls_config.h` to `mbedtls_config_default.h`; copy
`vendor/mbedtls_config_ios6.h` into the original configuration path.

For source integration, copy the shared sources, full Mbed TLS tree and
`vendor/mbedtls_glue.c` to the target project. Add the library C files and glue
to its Theos source list, include `vendor/mbedtls/include` and
`vendor/mbedtls/library`, and link the system frameworks referenced by the kit,
including Security. The target's Objective-C files use ARC. Use the target's
own architecture, SDK and deployment flags for every dependency object.

The historical `apply_tls.py` instead expects a precompiled
`libmbedtls_ios6.a` at the kit root. To use that route, compile all Mbed TLS
library C sources plus `vendor/mbedtls_glue.c` for the same target architecture,
SDK and deployment version, with the configured headers above, then archive
those objects using the cross-toolchain's `ar rcs libmbedtls_ios6.a ...`.
Do not mix host or arm64 objects into an armv7 archive.

Download the public Mozilla CA roots from `https://curl.se/ca/cacert.pem` to
`Resources/cacert.pem`. Set IOS_PROJECTS_DIR to the parent directory of your
projects and pass the project directory name to the integration helper.
Back up the target first: the helper replaces vendor and shared source files.

The build/deploy helper requires THEOS, IOS_PROJECTS_DIR and IOS_TEST_DEVICE
(SSH user@host). It changes the target project and installs a package; inspect
it before executing. This migration did not compile or device-test the kit.
No SDK, precompiled library, user credentials or device session is published.
