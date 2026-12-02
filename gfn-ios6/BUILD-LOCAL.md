# Building the source snapshot on Linux / WSL

Install Theos, an iOS cross-toolchain and an SDK you are entitled to use.
The Makefile selects SDK 9.3 for armv7 and 16.5 for rootless arm64.
SDKs, downloaded libraries, device settings and built packages are not bundled.

Before invoking make, reproduce the dependency setup in
`.github/workflows/build.yml`, preserving the upstream licenses:

- Fetch Mbed TLS **3.6.7** into `vendor/mbedtls` and apply the configuration
  replacement specified by the workflow (the original becomes
  `mbedtls_config_default.h`).
- Fetch Opus **1.4** into the directory specified by the workflow and apply
  its configuration/header preparation. The app compiles its audio decoder.
- Fetch Nayuki's QR Code generator at the workflow's pinned `QRCODEGEN_TAG`.
  Preserve its MIT copyright and permission notice.
- Download the public CA roots to `Resources/cacert.pem` from curl.se.
- Run the workflow's license collection step; the dependency licenses in
  THIRD-PARTY-NOTICES.md are not replaced by this application's MIT license.
- Install Pillow, DejaVu fonts and librsvg, then run
  `python3 tools/gen_assets.py Resources` and the icon-corner check.
- Review the workflow's SDK preparation steps for the toolchain in use.

From the project directory:

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

The workflow is retained as a reference recipe. It does not run automatically
on Forgejo. This migration has not rebuilt or device-tested GFN6, and does not
make new claims about compatibility or availability of NVIDIA services.

Use your own NVIDIA account in the application. No saved developer account,
session or device connection settings are included in this snapshot.
