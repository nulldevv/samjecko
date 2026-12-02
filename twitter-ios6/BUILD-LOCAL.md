# Local build (Linux / WSL)

Install Theos, a compatible iOS cross-toolchain and an SDK you are entitled
to use: 9.3 for classic armv7 or 16.5 for rootless arm64. Set THEOS accordingly.
Reproduce dependency preparation in `.github/workflows/build.yml`: fetch
Mbed TLS **3.6.7**, rename its default configuration to
`mbedtls_config_default.h`, install the supplied configuration, download
Mozilla CA roots, and collect license texts.

Install Pillow and rsvg-convert. Generate artwork with
`python3 tools/gen_assets.py Resources`, check it with
`python3 tools/check_icon_corners.py Resources`, review SDK preparation, then
run `make clean package FINALPACKAGE=1`. For rootless builds clean first and
add `THEOS_PACKAGE_SCHEME=rootless`.

Helper deployment is separate: see pi/README.md. The current Dockerfile
installs twifork, which imports as twikit; those installed dependencies retain
their own licenses. Review the nginx hostname and upstream before deployment.
No helper was deployed by this migration and no account cookies are bundled.

Forgejo Actions is disabled. Historical workflows remain references. Local
device configuration and compiled packages are excluded. This migration did
not rebuild or device-test Chirpie, or validate current X API behavior.
