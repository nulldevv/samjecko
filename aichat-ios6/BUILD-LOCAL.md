# Local build preparation

Use the current Makefile with Theos and an iOS cross-toolchain on Linux/WSL.
Provide an iOS 9.3 SDK for armv7 or 16.5 SDK for rootless arm64 that you are
entitled to use. SDKs and downloaded dependencies are not part of this snapshot.

Before running `make clean package FINALPACKAGE=1`, reproduce the dependency
preparation steps in `.github/workflows/build.yml` locally:

- **Mbed TLS 3.6.7:** unpack the upstream release into `vendor/mbedtls`, rename
  its stock `include/mbedtls/mbedtls_config.h` to `mbedtls_config_default.h`
  and install `vendor/mbedtls_config_ios6.h` as the replacement config.
- **iosMath 0.9.5:** unpack into `vendor/iosMath`. Copy the Latin Modern Math
  font and its plist into `Resources/mathFonts.bundle` as specified in the workflow.
- **CA roots:** download `https://curl.se/ca/cacert.pem` into `Resources/cacert.pem`.
- **Licenses:** preserve the MIT, Mbed TLS, iosMath and GUST font license texts
  using the workflow's license collection step. The app's MIT license does not
  replace the dependency licenses listed in THIRD-PARTY-NOTICES.md.
- **Images:** install Pillow and DejaVu fonts, run
  `python3 tools/gen_assets.py Resources`, then the icon-corner check.
- Review the workflow's iOS SDK preparation step for the installed toolchain.

Forgejo Actions is not enabled. The historical workflow is a build recipe, not
an automatically running service. This source migration does not claim a fresh
build or a device test.

`Resources/Providers.json` contains public provider definitions, not API keys.
Users supply their own provider credentials in the app. Device configuration,
saved conversations and accounts from development devices are not published.
