# Local source build (Linux / WSL)

The source snapshot does not include the downloaded Mbed TLS tree, CA bundle,
generated icons, SDKs or compiled packages. Before `make package`, prepare the
same dependencies used by `.github/workflows/build.yml`:

1. Install Theos, its compatible iOS cross-toolchain, Substrate development
   files and the required SDK (9.3 for armv7, 16.5 for rootless arm64).
   Use an SDK you are entitled to use.
2. Obtain the upstream **Mbed TLS 3.6.7 release archive**, including its license,
   and extract it into `vendor/mbedtls/`. Rename
   `include/mbedtls/mbedtls_config.h` within that tree to
   `mbedtls_config_default.h`, then copy `vendor/mbedtls_config_ios6.h` into
   its place as `include/mbedtls/mbedtls_config.h`.
3. Obtain the public CA bundle from `https://curl.se/ca/cacert.pem` and save it
   as `Resources/cacert.pem`. Do not substitute device certificates/private keys.
4. Install Pillow, DejaVu fonts and librsvg (`rsvg-convert`), then run
   `python3 tools/gen_assets.py Resources` and
   `python3 tools/check_icon_corners.py Resources`.
5. Preserve the dependency licenses under `Resources/licenses/` using the
   workflow's **Collect license texts** step. Review its **Patch the iOS 9.3
   SDK** step for the selected toolchain before building.
6. Set `THEOS` to the installed Theos directory, then run:

   ```sh
   make clean package FINALPACKAGE=1
   ```

The precise preparation commands are preserved in the workflow for reference;
Forgejo does not execute that workflow automatically. Device compatibility and
the build itself were not retested as part of source migration.

## Sample traffic

`loadSampleTraffic` and the request composer's initial values are synthetic
demonstration records defined in source. No recorded PCAP/HAR sessions, saved
requests or private device configuration are included in this source snapshot.
