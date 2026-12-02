# Lynxie

**Ultra-fast, GSM-friendly, Zero-JS text-first web browser for jailbroken iOS 5.0 – 10.x.**

Modern websites weigh megabytes of bloated JavaScript frameworks, tracking scripts, webfonts, and video ads. On vintage iOS devices (iPhone 3GS, 4, 4S, 5, iPad 1–4, iPad mini) or over slow cellular networks (2G / GPRS / EDGE / slow 3G), standard Safari or heavy WebKit engines either crawl, run out of memory, or crash under Jetsam memory limits.

**Lynxie** brings the lightning speed and lightweight simplicity of the legendary **Lynx** terminal browser to iOS touch devices:
- **Direct TLS 1.2 and TLS 1.3 Stack (Mbed TLS)** with modern CA root certificates: opens any modern HTTPS site directly on iOS 5–10 without any external proxy or relay server.
- **Zero-JS Engine**: Strips `<script>`, `<style>`, `<svg>`, tracking beacons, and popups. Zero JavaScript execution overhead, zero memory pressure.
- **GSM Traffic Optimizer**: Live data meter badge displaying bytes transferred over the wire, savings percentage (typically 95%–99% vs standard web), and load time.
- **Lynx Links List Sheet (`[#]`)**: Instant modal list of all links on the current page with index numbers, labels, and URLs (inspired by Lynx `Shift+L`), with real-time search filtering.
- **Numbered Links Mode (`[1]`, `[2]`, `[3]`)**: Optional Lynx-style numbered link badges next to all hyperlinks.
- **Smart Image Loading**:
  - *No Images (Text Only / GSM Extreme)*: 0 bytes transferred for images.
  - *Tap to Load*: Inline placeholder buttons `[📷 Image: alt text — Tap to load]` that download individual images on demand via mbedTLS.
  - *Always Load*: Loads images automatically.
- **Reader Mode & Noise Filter**: Heuristically extracts the core article and content while stripping navigation clutter, social share widgets, and cookie banners.
- **Form & Search Submissions**: Interactive GET and POST form submissions without requiring JavaScript.
- **Offline Reading List**: Save complete sanitized articles directly to local device storage to read offline with zero internet connection.
- **Skeuomorphic iOS 6 Design**: Authentic brushed slate navigation bars, tactile buttons, linen textured settings, and multi-tab browsing.
- **Multiple Visual Themes**:
  - *Classic Paper*: Warm off-white background with book typography.
  - *Night / Dark*: Deep charcoal night reading mode.
  - *Green Phosphor CRT*: Classic retro terminal aesthetic with glowing green text on black.
  - *Amber CRT*: Vintage amber monochrome phosphor display.
- **Bilingual Localization**: Native English (`en`) and Czech (`cs`).

---

## Requirements

- **Jailbroken** iOS device running **iOS 5.0 through iOS 10.x** (`armv7`, universal iPhone & iPad).
- Tested and verified on **iPhone 4S with iOS 6.1.3**.

---

## Installation

### Via Debian Package (.deb)
1. Copy the `.deb` file from `packages/` to your device (via SCP, Filza, iFile, or 3uTools).
2. Install over SSH:
   ```bash
   dpkg -i com.ios6.lynxie_1.0.0_iphoneos-arm.deb
   uicache
   ```
3. The Lynxie icon will appear on your home screen.

---

## URL Scheme Integration

Other apps, tweaks, Activator, or terminal commands can trigger Lynxie via the `lynxie:` scheme:
- Open a web page: `uiopen "lynxie://open?url=https://html.duckduckgo.com/html/"`
- Open links list: `uiopen lynxie://links`
- Open bookmarks: `uiopen lynxie://bookmarks`
- Open tabs: `uiopen lynxie://tabs`
- Open settings: `uiopen lynxie://settings`
- Switch theme: `uiopen "lynxie://theme?mode=green"` (or `amber`, `night`, `paper`)
- Toggle numbered links: `uiopen "lynxie://numbered?mode=1"`
- Capture snapshot: `uiopen lynxie://snapshot` (saves to `/var/tmp/screen.png`)

---

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 6.1 for the classic build from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
