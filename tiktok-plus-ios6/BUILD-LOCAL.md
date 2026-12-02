# Local build (Linux / WSL)

Use Theos, a compatible iOS cross-toolchain and an SDK you are entitled to use:
9.3 for classic armv7 or 16.5 for rootless arm64. Set THEOS accordingly.

Follow `.github/workflows/build.yml` for Mbed TLS **3.6.7** preparation,
configuration replacement, Mozilla CA roots and license collection. Preserve
the signer licenses in docs/licenses, Resources/licenses-source and the
additional attribution in docs/third-party.md. The root MIT license does not
replace Apache-2.0 terms for adapted signer sections.

Generate artwork with `python3 tools/gen_assets.py Resources` (Pillow and
rsvg-convert) and run `python3 tools/check_icon_corners.py Resources`. Review
SDK preparation, then run `make clean package FINALPACKAGE=1`. For rootless
builds clean first and pass `THEOS_PACKAGE_SCHEME=rootless`.

The direct client is described in docs/direct-client.md. Historical helper
sources remain in pi/ and have separate setup instructions; they are not a
requirement of the direct client. Parser tests use synthetic session fixtures,
not actual logins. tools/session-transfer.m is an unbundled developer tool;
it accesses a device session only when explicitly run on an authorized device.

Forgejo Actions is disabled. Local device configuration, real account sessions
and compiled packages are excluded. This migration did not rebuild or
device-test the app, or validate acceptance of account actions by TikTok.
