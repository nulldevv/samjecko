# Local build (Linux / WSL)

Install Theos, a compatible cross-toolchain and an iOS 9.3 SDK you are entitled
to use. Set THEOS to the installation directory. The Makefile defines the
supported target architecture and minimum OS version.

Before running `make clean package FINALPACKAGE=1`, reproduce the preparation
steps from `.github/workflows/build.yml`, in order:

1. Fetch the pinned Mbed TLS, Brotli, WOFF2 and libwebp dependencies. Apply the
   supplied TLS configuration and decoder-only source preparation.
2. Fetch Mozilla CA roots and prepare the ad-block list.
3. Build the trimmed core-js bundle, download the pinned JavaScript polyfills,
   apply the workflow's patches, and generate/minify the required page scripts.
4. Prepare the Browserscore feature tests with their MIT notices.
5. Generate icons/launch images and review the SDK preparation for your
   installed toolchain, then package the application.

THIRD_PARTY_NOTICES.md and Resources/licenses.html retain the original
component notices and full license texts. Keep them in redistributed builds.
Historical GitHub workflows remain build references; Forgejo Actions is
disabled. See docs/DEVELOPMENT.md for engine and device-tool details.

The mixed downloaded website fixtures and local experiments under
tools/babel-test and downloaded CSS under tools/samples are not published.
Top-level authored regression pages, module fixtures and TLS probe sources
are retained. Tests that refer to excluded fixtures need separately supplied
inputs. tools/xhr-test.bin is the synthetic byte sequence 0 through 255.
Local device configuration, packages and old Git history are excluded.
This migration did not rebuild or device-test Surfari.
