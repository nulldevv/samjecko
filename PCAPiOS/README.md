# PCAPiOS

**PCAPiOS** is a native HTTP/HTTPS request, argument, link, and TLS packet inspector for **iOS 5.0 – 10.3.4** (`armv7`) and **iOS 14.0 – 17+** (`arm64` rootless), inspired by **PCAPdroid** and built to help restore broken legacy iOS apps and audit unofficial clients.

## Features

- **In-Process MobileSubstrate Inspector (`PCAPiOSHook.dylib`)**:
  - Automatically hooks `NSURLConnection` and `NSURLSession` across installed iOS 5–10 apps.
  - Captures decrypted **GET**, **POST**, **PUT**, **DELETE**, and **HEAD** requests and responses *before* TLS encryption — no root CA certificate installation or SSL pinning bypass required.
  - Captures app display name, bundle ID, PID, HTTP status codes, and `NSError` codes (including legacy iOS `-1200` SSL handshake errors).
- **Local HTTP & HTTPS `CONNECT` Proxy (`127.0.0.1:8888`)**:
  - Built-in local proxy server with custom **TLS `ClientHello` SNI, TLS version, and cipher suite parser**.
  - Captures plaintext HTTP traffic and inspects HTTPS `CONNECT` tunnels from system daemons, WebViews, or other devices on the Wi-Fi LAN.
- **Arguments, Values, Cookies & Links Extractor**:
  - Dedicated **Args & Values** tab on every request breaks down:
    1. **URL Query Arguments** (`?key=value`)
    2. **POST / Body Arguments & Values** (`application/x-www-form-urlencoded`, flattened JSON key-paths, and `multipart/form-data` fields)
    3. **Cookies** (`Cookie` and `Set-Cookie` pairs)
    4. **Discovered Links & Endpoints** (automatically extracts `http://` and `https://` URLs from headers and response payloads)
- **Request Composer & Modern TLS 1.2 Replay (`mbedTLS 3.6.7`)**:
  - Replay any captured request or craft custom `GET` / `POST` / `PUT` / `DELETE` requests over **embedded Mbed TLS 3.6.7** (`TLS 1.2` + `ECDHE` + `SNI`), bypassing iOS 5–9 SecureTransport TLS limitations so you can test whether a legacy app endpoint still works on modern servers.
- **Host Rewrite Rules**:
  - Redirect requests from defunct domains (e.g. `api.vineapp.com` -> `api.vinearchive.org`) on the fly inside both `PCAPiOSHook.dylib` and the replay engine.
- **PCAP, HAR, JSON & cURL Export**:
  - Synthesizes valid **Wireshark / PCAPdroid `.pcap`** files (with IPv4/TCP framing), **HTTP Archive `.har` (v1.2)** files, **JSON session dumps**, and **cURL shell scripts**.

## Compatibility

- **32-bit Legacy Build (`armv7`)**: iOS **5.0, 5.1.1, 6.x, 7.x, 8.x, 9.x, 10.3.4** (`TARGET = iphone:clang:9.3:5.0`, verified with `-Wunguarded-availability`).
- **64-bit Modern Build (`arm64`)**: iOS **14.0 – 17+** (rootless `.deb` and TrollStore / Sideloadly `.ipa`).

On iOS 5–10, the Cydia package includes both the app and the capture hook. If you use AppSync, use the 1.0.5 or later legacy IPA, which appears as **PCAPiOS IPA**. Its separate bundle identifier lets it coexist with the Cydia package. Use one PCAPiOS app at a time and reopen the apps whose traffic you want to capture after installing or updating the hook. The new IPA has its own history. Export any captures you want to keep from an older IPA before switching.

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
