# Gramify

Independent native Instagram client for jailbroken iOS, with Czech and English
interface resources. The source includes account authentication, browsing,
direct messaging, realtime updates and local voice-message decoding.

Gramify is not affiliated with or endorsed by Meta or Instagram. It requires
the user's own account and depends on third-party services whose behavior can
change. Source publication does not imply current service compatibility.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for dependency preparation and local builds,
[LICENSE](LICENSE) for the original code's MIT license, and
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for dependency notices.

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build or SDK 16.5 for rootless from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
