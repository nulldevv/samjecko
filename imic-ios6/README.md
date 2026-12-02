# iMic Remote (iOS 6)

Real-time wireless microphone streaming client for iOS 5.0 - 10.3 (armv7).

## Features
- **Zero latency**: Streams raw 16-bit PCM audio packets over UDP (or TCP) directly to your PC.
- **Skeuomorphic Retro UI**: Analog LED-style multi-segment VU meter with decibel markings, toggle controls.
- **Configurable**: Target IP, port, protocol (UDP/TCP), and audio sample rate (16kHz voice, 44.1kHz CD, 48kHz studio).
- **Background Mode**: Audio session keeps streaming even when screen is locked.
- **PC Receiver Included**: Python companion script in `pc-receiver/receiver.py`.

## Building
```bash
export THEOS=~/ios6dev/theos
make package FINALPACKAGE=1
```

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.
