# Local build (Linux / WSL)

This project retains its existing GPLv3 license. Bundled moonlight-common-c,
ENet, nanors and PSTCollectionView retain their original licenses and notices.
Local changes to Moonlight are documented in vendor/moonlight-common-c/ARTLIGHT.md.

Install Theos, a compatible iOS cross-toolchain and an SDK you are entitled
to use: 9.3 for armv7 or 16.5 for rootless arm64. Set THEOS accordingly.
Follow `.github/workflows/build.yml` for its pinned Mbed TLS and Opus source
preparation, TLS configuration, generated resources and license collection.
Do not replace the modified bundled Moonlight source with an arbitrary
upstream version without carrying forward the documented compatibility changes.

Install the workflow's artwork dependencies, including Pillow and rsvg-convert,
and run `python3 tools/gen_assets.py Resources` followed by
`python3 tools/check_icon_corners.py Resources`. Review SDK preparation for
your toolchain, then run `make clean package FINALPACKAGE=1`. For rootless
arm64 clean first and pass `THEOS_PACKAGE_SCHEME=rootless`.

Forgejo Actions is disabled; historical workflows remain build references.
Local device configuration and compiled packages are excluded. No paired-host
credentials are bundled. This migration did not rebuild or device-test
Artlight, or test live streaming with a host PC.
