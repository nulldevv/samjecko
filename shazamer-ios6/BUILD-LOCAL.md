# Build locally (Linux / WSL)

Install Theos with its compatible Linux iOS cross-toolchain, an appropriately
obtained iOS 9.3 SDK, Python 3 with Pillow, and rsvg-convert. The separate rootless
target requires SDK 16.5. The historical `.github/workflows/build.yml` lists the
host dependencies; Forgejo Actions is disabled.

Before building:

1. Extract the complete Mbed TLS 3.6.7 release to `vendor/mbedtls`. Preserve its
   LICENSE. Rename `include/mbedtls/mbedtls_config.h` to
   `mbedtls_config_default.h` and copy `vendor/mbedtls_config_ios6.h` into
   `include/mbedtls/mbedtls_config.h`, as in the historical workflow.
2. Fetch https://curl.se/ca/cacert.pem into `Resources/cacert.pem`, retaining
   its Mozilla/MPL-2.0 provenance.
3. Run `python3 tools/gen_assets.py Resources`.
4. Create `Resources/licenses` and include LICENSE, THIRD-PARTY-NOTICES.md,
   LICENSES/* and the Mbed TLS license with the app.
5. Set `THEOS` and run `make clean package FINALPACKAGE=1`. For the separate
   modern package, use `THEOS_PACKAGE_SCHEME=rootless`.

The migration publishes source and build instructions, not a new tested binary.
Private device configuration, recordings and compiled packages are excluded.
Use your own device address for installation. Do not commit `tools/local.json`.

## Licensing scope

The existing notices identify the fingerprinting implementation as adapted from
SongRec. The combined application is therefore distributed here under GPLv3
(LICENSE), with the original MIT notice preserved in LICENSES/Shazamer-original-MIT.txt
for independently authored portions. It does not grant MIT rights to SongRec
adaptations. This migration changes documentation/notices, not the DSP algorithm.

Librezam was named as a protocol reference in the existing notes, not as a
bundled component. Its upstream license is AGPLv3, not the MIT label previously
written here. No Librezam JavaScript modules or extension assets are in this
snapshot. The reference's license is recorded without claiming it is owned by
this project or changing its terms.
