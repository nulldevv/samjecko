# Local build (Linux / WSL)

Install Theos and an iOS cross-toolchain, with an SDK you are entitled to use:
9.3 for classic armv7, or 16.5 for rootless arm64. Set `THEOS` accordingly.

Prepare dependencies using the steps in `.github/workflows/build.yml`:

1. Extract Mbed TLS **3.6.7** into `vendor/mbedtls`. Rename its
   `include/mbedtls/mbedtls_config.h` to `mbedtls_config_default.h` and copy
   `vendor/mbedtls_config_ios6.h` to the original configuration path.
2. Extract libwebp **1.3.2** into `vendor/libwebp`, keeping its upstream licenses.
3. Download the public Mozilla CA bundle from curl.se to `Resources/cacert.pem`.
4. Install Pillow and DejaVu fonts. Run `python3 tools/gen_assets.py Resources`
   and `python3 tools/check_icon_corners.py Resources`.
5. Review the workflow's SDK preparation for your installed toolchain, then run
   `make clean package FINALPACKAGE=1`. For arm64, clean and add
   `THEOS_PACKAGE_SCHEME=rootless`.

The Forgejo snapshot compiles Mbed TLS from source with its supplied platform
glue instead of linking the local precompiled `vendor/libmbedtls_ios6.a`.
This avoids distributing an architecture-specific binary as a build dependency.
Downloaded dependency trees, compiled packages, personal feed snapshots and
one-off scripts inspecting those snapshots are excluded. Original local files
are retained. The Foundation regression test `tools/check_feedback.m` and the
application's device test bridge are included.

Forgejo Actions is disabled. Historical workflow files document preparation;
this migration did not rebuild or device-test the application. Preserve the
dependency license texts when redistributing builds; see THIRD-PARTY-NOTICES.md.
