# Local build (Linux / WSL)

Install Theos, a compatible iOS cross-toolchain and an SDK you are entitled to
use: 9.3 for classic armv7 or 16.5 for rootless arm64. Set THEOS to its location.

Follow the dependency preparation in `.github/workflows/build.yml` before
`make clean package FINALPACKAGE=1`:

- Fetch Mbed TLS **3.6.7** into `vendor/mbedtls`. Preserve its LICENSE, rename
  the upstream configuration to `mbedtls_config_default.h`, and install the
  supplied `vendor/mbedtls_config_ios6.h` in its place.
- Fetch the complete Zstandard source and run its single-file-library
  `combine.py` as shown in the workflow to generate `vendor/zstd/zstddeclib.c`.
  Copy `zstd.h` and `zstd_errors.h` from that same checkout, with LICENSE and
  COPYING. The historical workflow fetches the current upstream branch;
  record the checkout commit if you need a reproducible build.
- Review the SDK preparation steps for your installed toolchain. Application
  icons are included; `tools/make-icon.ps1` contains their drawing source.

For rootless builds, clean and pass `THEOS_PACKAGE_SCHEME=rootless` to make.
The offline regression test is `tools/zim-selftest.m`; its build instructions
are in the historical workflow. Forgejo Actions is disabled. This migration
did not rebuild or device-test the application.

Personal device configuration, downloaded ZIM archives, reading histories and
compiled packages are excluded. The incomplete local Zstandard header copy is
also omitted; obtain matching headers from the complete dependency above.
