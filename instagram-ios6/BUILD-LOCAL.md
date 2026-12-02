# Local build preparation

Install Theos and a compatible iOS cross-toolchain with an SDK you are entitled
to use (9.3 for armv7, 16.5 for rootless arm64). Follow the dependency preparation
in `.github/workflows/build.yml` before running make:

- Prepare Mbed TLS at the version pinned in the workflow. Rename its stock
  `mbedtls_config.h` to `mbedtls_config_default.h`, then install the supplied
  `vendor/mbedtls_config_ios6.h` configuration.
- Fetch the public CA roots to `Resources/cacert.pem` from curl.se.
- Run `bash tools/build_voice_codecs.sh legacy` (or `rootless` for arm64).
  This script fetches hash-pinned libogg, Opus and opusfile sources and builds
  the selected architecture. Preserve their license notices.
- Collect the app/dependency license files as specified in the workflow.
- Install Pillow, DejaVu fonts and librsvg; run
  `python3 tools/gen_assets.py Resources` and the icon-corner check.
- Review the workflow's SDK preparation for the installed toolchain.

Set `THEOS` to your installation and run `make clean package FINALPACKAGE=1`.
Historical GitHub workflows are retained as a recipe; Forgejo Actions is disabled.
The source migration did not rebuild or retest the app on a device.

No account databases, real conversations, captures, credentials or SDKs are
included. Configure your own device addresses and sign in with your own account.

## Public audio fixture

The public snapshot replaces the old unproven audio fixture with a newly
generated 0.4-second 440 Hz tone: stereo Opus at 48 kHz, with no speech or music.
It can be regenerated with FFmpeg:

```sh
ffmpeg -f lavfi -i sine=frequency=440:sample_rate=48000:duration=0.4 -ac 2 -c:a libopus -b:a 48k -map_metadata -1 Resources/fixtures/voice-opus.ogg
```

This preserves the existing decoder test's input format. The original private
working-copy fixture is not modified by the source export.
