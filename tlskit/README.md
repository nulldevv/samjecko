# TLSkit for legacy iOS

Shared Objective-C HTTP/TLS networking, keychain, settings and compatibility
sources used by the legacy iOS applications. This is not a standalone app.

Original integration code is MIT. Mbed TLS sources, compiled libraries and
Mozilla CA bundles are obtained separately under their own terms. See
BUILD-LOCAL.md and THIRD-PARTY-NOTICES.md.

`apply_tls.py` is a historical integration helper: it replaces the target's
vendor directory and overwrites matching shared source files and Makefile
settings. Use only on a disposable working copy and inspect the diff before
accepting it. Manual integration is also possible. `build_and_deploy.sh`
builds and installs the selected project on the explicitly supplied device.

## Forgejo source snapshot

Current local source, without private Git history, device configuration or compiled packages. Original local files are unchanged. Historical `.github` workflows and `tools/gh-*` helpers are retained as reference only; Forgejo Actions is disabled. This migration did not rebuild or device-test the app.

### Local integration

See BUILD-LOCAL.md. This is a shared source kit, not a standalone Theos application.

### Contributions

Fork the repository and submit a pull request to `main`, describing the problem, changes and validation. Only the maintainer may merge; direct pushes to main are disabled. Do not commit credentials, private messages, device backups, SDKs, decrypted apps or downloaded media.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local integration

See BUILD-LOCAL.md. This is a shared source kit, not a standalone Theos application.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
