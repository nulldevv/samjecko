# Local build (Linux / WSL)

Use Theos with a compatible iOS cross-toolchain and an SDK you are entitled to
use: SDK 9.3 for armv7 or 16.5 for rootless arm64, as selected by the Makefile.

Before `make clean package FINALPACKAGE=1`, reproduce the preparation steps in
`.github/workflows/build.yml`: fetch Mbed TLS **3.6.7** into `vendor/mbedtls`,
rename its original configuration to `mbedtls_config_default.h`, install the
supplied `vendor/mbedtls_config_ios6.h`, download the public CA roots into
`Resources/cacert.pem`, and collect the dependency license texts. Install Pillow
and the fonts used by `tools/gen_assets.py`, then generate the icon/launch images.
Review the workflow's SDK preparation step for your toolchain.

Set `THEOS` to the installed Theos directory. Forgejo does not execute the
historical GitHub workflow automatically. This source migration did not rebuild
or device-test the app.

No user torrents, downloaded media, transfer history, device configuration,
compiled packages or SDKs are included. The original application source is MIT;
the external dependencies and references keep their notices in
THIRD-PARTY-NOTICES.md. Source publication does not change their licenses.
