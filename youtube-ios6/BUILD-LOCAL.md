# Local builds (Linux / WSL)

Use Theos, a compatible Linux iOS cross-toolchain, an appropriately obtained
iOS 9.3 SDK for armv7 or SDK 16.5 for the separate rootless target, Python 3
with Pillow, and rsvg-convert. Forgejo Actions is disabled; the historical
`.github/workflows/build.yml` is a reference for build prerequisites.

1. Extract the complete Mbed TLS 3.6.7 release into `vendor/mbedtls`, retaining
   its license. Rename `include/mbedtls/mbedtls_config.h` to
   `mbedtls_config_default.h`, then copy `vendor/mbedtls_config_ios6.h` to
   `include/mbedtls/mbedtls_config.h`.
2. Fetch https://curl.se/ca/cacert.pem into `Resources/cacert.pem`; preserve
   its Mozilla/MPL-2.0 notice.
3. Prepare service configuration as below, then run
   `python3 tools/gen_assets.py Resources`.
4. Create `Resources/licenses` and copy LICENSE, THIRD-PARTY-NOTICES.md,
   `vendor/mbedtls/LICENSE` and `vendor/PSTCollectionView/LICENSE` there using
   distinct filenames (as in the historical workflow).
5. Set `THEOS`, then run `make clean package FINALPACKAGE=1`.
   Use `THEOS_PACKAGE_SCHEME=rootless` only for the separate modern target.

## Service configuration in the public export

The source export omits three hardcoded service values from TBAccount.m. Copy
`Config/TBServiceConfig.example.h` to `Config/TBServiceConfig.h` and supply your
own authorized Google device-flow client ID, client secret and InnerTube API
configuration. The copied header is private and must not be committed. These
are application credentials, not an account's refresh token or cookies.

Without the header, the defaults are empty: the app can compile, but account
features that require these values are not configured. Settings -> Account
already supports overriding the client ID/secret. The existing Makefile also
supports `TUBIE_GOOGLE_CLIENT_SECRET`. The account logic remains in the source;
this migration did not test sign-in or playback with replacement configuration.

The optional `tools/ytresolve.py` helper uses a separately installed yt-dlp;
its documentation describes setup and the `YTRESOLVE_KEY` environment variable.
No account data, device configuration, helper secrets, videos or compiled
packages are included. Historical GitHub-specific scripts are retained for
reference. This migration did not rebuild or device-test Tubie.
