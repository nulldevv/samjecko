# Local source build

Use Linux / WSL with Theos, a compatible iOS cross-toolchain, SDK 9.3 for armv7
or SDK 16.5 for the separate rootless target, Python 3/Pillow, rsvg-convert and
the host dependencies listed in `.github/workflows/build.yml`. Obtain SDKs
separately from a source you are entitled to use.

Before `make`, prepare the dependencies as described in the historical workflow:

1. Fetch the complete Mbed TLS 3.6.7 release into `vendor/mbedtls`, retaining
   its license. Rename its `include/mbedtls/mbedtls_config.h` to
   `mbedtls_config_default.h`, then copy `vendor/mbedtls_config_ios6.h` into
   `include/mbedtls/mbedtls_config.h`.
2. Download the CA bundle from https://curl.se/ca/cacert.pem into
   `Resources/cacert.pem`, retaining its provenance and MPL-2.0 notice.
3. Run `python3 tools/gen_assets.py Resources`.
4. Create `Resources/licenses` and copy the root LICENSE, THIRD-PARTY-NOTICES.md,
   Mbed TLS LICENSE and the texts in LICENSES/ into it. Keep the license footer
   in `vendor/stb_vorbis.c` intact.
5. Set `THEOS`, then run `make clean package FINALPACKAGE=1`. Set
   `THEOS_PACKAGE_SCHEME=rootless` only for the separate modern target.

Forgejo Actions is disabled. The `.github` workflows and GitHub-specific helper
scripts are historical references; no GitHub token is required for local builds.
Device addresses must be supplied locally. Never commit `tools/local.json`,
keychain exports, account sessions, downloaded music or compiled packages.

This migration publishes source only. It did not rebuild the app, log into
Spotify or repeat device/playback tests. The protocol client ID in S6Tokens.m is
the public client identifier documented in S6Tokens.h, not an account login.
