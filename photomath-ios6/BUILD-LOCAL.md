# Local source build (Linux / WSL)

Install Theos, an iOS cross-toolchain and an SDK you are entitled to use:
9.3 for armv7, or 16.5 for rootless arm64. Before building, follow the dependency
preparation in `.github/workflows/build.yml`:

1. Fetch Mbed TLS **3.6.7** into `vendor/mbedtls`. Rename the stock configuration
   to `include/mbedtls/mbedtls_config_default.h`, and install
   `vendor/mbedtls_config_ios6.h` as the replacement `mbedtls_config.h`.
2. Fetch iosMath **0.9.5** into `vendor/iosMath`, then run
   `python3 tools/patch_iosmath_legacy.py vendor/iosMath`. The accompanying
   SHA-256 manifest identifies the expected upstream files. Copy the math font
   and font plist to `Resources/mathFonts.bundle` as shown in the workflow.
3. Obtain public CA roots from `https://curl.se/ca/cacert.pem` and save them to
   `Resources/cacert.pem`. Preserve their licensing information.
4. Run the workflow's license collection steps, preserving the Mbed TLS, iosMath
   and Latin Modern Math font notices alongside the app's MIT license.
5. Install Pillow and DejaVu fonts, then run
   `python3 tools/gen_assets.py Resources` and the icon-corner check.
6. Review the workflow's SDK preparation step, set `THEOS` to the installed
   Theos directory, and run `make clean package FINALPACKAGE=1`.

SDKs, downloaded dependencies, test-device photographs, saved problems and API
keys are not included. Supply your own API key through the app if using online
recognition. Historical GitHub automation is reference material; Forgejo Actions
is disabled. This source migration does not claim a new build or device test.
