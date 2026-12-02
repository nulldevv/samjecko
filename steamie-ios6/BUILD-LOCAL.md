# Local build (Linux / WSL)

This source retains its existing GPLv3 license. It is not relicensed to MIT.
See THIRD-PARTY-NOTICES.md for inherited code and dependency attribution.

Use Theos with a compatible cross-toolchain and an SDK you are entitled to use:
9.3 for classic armv7, or 16.5 for rootless arm64. Set THEOS accordingly.
Follow `.github/workflows/build.yml` to fetch Mbed TLS **3.6.7**, install the
provided configuration, fetch Mozilla CA roots, and collect dependency notices.
The bundled Nayuki QR source retains its full MIT headers. The generated
SteamProtocol.json is layout metadata; tools/steam_protocol.py documents its
generation from protocol definitions. No Steam SDK is bundled.

Generate artwork with `python3 tools/gen_assets.py Resources` using Pillow
and the workflow's fonts/tools; run the corner check. Review SDK preparation,
then run `make clean package FINALPACKAGE=1`. For rootless builds clean first
and pass `THEOS_PACKAGE_SCHEME=rootless`.

Forgejo Actions is disabled. Research captures, device-test output, compiled
packages, local configuration and personal verification records are excluded.
This publication does not restore Steamie to Cydia or test account sign-in.
Historical feature descriptions are not a new verification of current service
behavior. This migration did not rebuild or device-test the application.
