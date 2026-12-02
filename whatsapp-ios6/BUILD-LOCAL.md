# Source snapshot and local builds

This is the whatsapp-ios6 working-directory snapshot, not a newly tested release.
The companion repository preserves the other local working copy. They differ
in RTC diagnostics/error handling and a few imports/declarations; neither was
silently merged over the other. See MIGRATION-VARIANTS.md.

Private browser profiles, contacts/chat exports, feedback submissions, extracted
original WhatsApp application resources, packages and old Git history are omitted.
Built-in personal contact mappings were removed in the public export; contact
mappings learned from the user's own account remain supported. Diagnostic
examples use placeholders. Original local files were retained.

The original Resources/*.lproj directories contained extracted proprietary
translations and language packs. They are not included or relicensed under MIT.
The source snapshot falls back to the strings passed to NSLocalizedString; it
has not been tested for complete UI wording. New independently authored
translations can be contributed. No official WhatsApp IPA or binaries are needed
in the published source tree.

## Build prerequisites

Use Linux / WSL with Theos, a compatible iOS toolchain and an appropriately
obtained SDK 9.3 for armv7 or SDK 16.5 for the separate rootless target.
The classic Makefile targets iOS 6.0. Install the host dependencies listed in
.github/workflows/build.yml; Forgejo Actions is disabled.

Fetch Mbed TLS 3.6.7 into vendor/mbedtls and libopus 1.4 into vendor/opus.
Retain their complete sources/licenses. Prepare the Mbed TLS configuration as
in the workflow: rename mbedtls_config.h to mbedtls_config_default.h, then
copy vendor/mbedtls_config_ios6.h into include/mbedtls/mbedtls_config.h.
Fetch qrcodegen.c/qrcodegen.h at the workflow's QRCODEGEN_TAG into
vendor/qrcodegen, retaining Nayuki's MIT headers/license. Monocypher is vendored
and retains its original dual-license notice.

Run python3 tools/gen_assets.py Resources. Create Resources/licenses and copy
LICENSE, THIRD-PARTY-NOTICES.md, LICENSES/* and the dependency license texts
there with distinct names. Set THEOS, then make clean package FINALPACKAGE=1.
Use THEOS_PACKAGE_SCHEME=rootless only for the separate modern target.
For desktop core tests, see desktop/Makefile and its host Mbed TLS configuration.

The source migration did not build, pair an account, send messages or test calls.
GitHub-specific scripts remain historical references. Supply your own local
configuration and device addresses; never commit sessions, keys or chat exports.

Literal account identifiers in offline fixtures were consistently replaced by
zero-prefixed placeholders. Their test comparisons were updated together; the
self-tests were not rerun during source migration.
