# Local build (Linux / WSL)

Use Theos with a compatible iOS cross-toolchain and an iOS 9.3 SDK you are
entitled to use. Set THEOS accordingly. The application and separate shell
package have their deployment targets in their respective Makefiles.

Reproduce preparation from `.github/workflows/build.yml` in order:

1. Install its Node.js version and run `npm ci` in `web/` using the lockfile.
2. Run the workflow's Vite build, ES5 lowering, worker build and site assembly
   commands. The generated site belongs in `Resources/site`, including the
   generated third-party license list. ES5 lowering needs the documented
   increased Node memory and stack limits.
3. Fetch the pinned Mbed TLS, Brotli, WOFF2 and libwebp sources, and apply the
   configuration/decoder preparation exactly as in the workflow. Preserve
   all dependency licenses and notices.
4. Fetch public CA roots and build the engine's JavaScript polyfills as shown
   in the workflow. Generate icons using `tools/gen_assets.py` with Pillow
   and rsvg-convert. Review the SDK preparation for your toolchain.
5. Run `make clean package FINALPACKAGE=1` for the app and separately run
   `make -C shell clean package FINALPACKAGE=1` for Kodium Shell.

Kodium Shell is a separate runtime dependency for terminal functionality; do
not distribute only the application when offering that feature. Existing
THIRD_PARTY_NOTICES.md contains the applicable component licenses and credits.

Forgejo Actions is disabled. Historical GitHub workflow files remain build
references. Downloaded node_modules/toolchains, generated dist/dist-report
outputs, local device configuration and compiled packages are excluded.
This migration did not rebuild or device-test either package.
