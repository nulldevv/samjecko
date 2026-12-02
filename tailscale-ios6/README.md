# Tailscale for iOS 6

Universal (iPhone + iPad) native **Tailscale & Headscale client** for **jailbroken iOS 5.0–10.3** devices (`armv7`, e.g. iPhone 4S, iPhone 5, iPad 2, iPad mini), with a secondary build for **64-bit devices on iOS 14–17** (`arm64`: rootless jailbreaks and TrollStore) preserving the authentic skeuomorphic iOS 6 aesthetic.

This source currently provides API-based device management and diagnostics. It does not provide a working Tailscale/Headscale VPN connection. Reaching private tailnet addresses requires a separately functioning VPN client.

## Current connection limits (2026-11-16)

- Reports **#155 and #156 remain open for full VPN functionality**. The experimental tunnel has no compatible registration or WireGuard handshake. Its connect entry point now returns an unsupported error before changing routes, instead of showing a misleading Connected state.
- Headscale management requires an **API key** from `headscale apikeys create`. A **preauth key** enrolls a VPN node and cannot authenticate the management API. Enter the server base URL without `/api/v1`. Authentication failures now explain this distinction in Czech and English.
- Listing machines via the API does not enroll this iOS device or make their `100.x` addresses reachable. The built-in “Ping” is a TCP port probe, not an ICMP or Tailscale protocol ping; a closed service port can fail even when a device is online.
- Official Tailscale API and DERP-map HTTPS requests now verify the certificate and hostname using the bundled CA roots. Custom Headscale/local HTTPS retains the historical certificate-verification bypass for compatibility with self-signed setups; do not treat that custom connection as authenticated transport. A future change needs explicit custom trust configuration.
- Exit-node, proxy and file-transfer screens are experimental and do not establish connectivity. They require independently working routing/services. Historical feature claims below are not proof of an interoperable VPN.
- This change is local source only. No version bump, device test, server deployment or full-VPN claim accompanies it. Run `python3 tools/check_connection_safety.py` for source regression checks.

---

## Why it is special

1. **Standalone Modern TLS 1.2+ Stack**:
   The official Tailscale API (`api.tailscale.com`) and modern Headscale servers enforce TLS 1.2/1.3 with AEAD cipher suites (such as `ECDHE-RSA-AES128-GCM-SHA256`). The vintage iOS 6 `SecureTransport` networking stack cannot negotiate these ciphers natively (often causing SSL `-9836` or `-1200` errors). Tailscale for iOS 6 bundles its own embedded **Mbed TLS 3.6.7** engine, so the app connects directly to Tailscale servers with zero external developer relays.
2. **iOS 6 Traffic Routing Assistant**:
   Because iOS 6 lacks modern `NetworkExtension.framework` (which Apple introduced in iOS 8/9), the app includes a tailored **Wi-Fi Proxy Assistant**: select any Tailscale exit node in your tailnet, and the app provides 1-tap configuration instructions (and `.mobileconfig` / SOCKS proxy values) to route Safari, App Store, Cydia, and background daemons through your exit node.
3. **Multi-Backend Support**:
   Works out of the box with:
   - **Tailscale Official SaaS** (`https://api.tailscale.com/api/v2`) via Personal Access Tokens (`tskey-api-…`).
   - **Headscale** self-hosted control servers (`/api/v1`).
   - **Tailscale Local Daemon** (`/localapi/v0/status`).
   - **Interactive Demo Mode**: explore a simulated Tailnet with 5 real devices, exit nodes, and diagnostics without needing an API key upfront.

---

## Features

- **Machines & Tailnet Explorer**:
  - Live list of all Tailnet devices with authentic iOS 6 glossy status badges (Green "Online", Grey "Last seen Xm ago", Blue "Exit Node", Purple "SSH").
  - OS icons tailored for iOS 6 (Apple, Linux, Windows, Android, Synology NAS / Server, FreeBSD).
  - Search bar and segmented filter: `All` | `Online` | `Exit Nodes` | `Shared`.
  - Machine details view: MagicDNS FQDN, Tailscale IPv4 (`100.x.y.z`) and IPv6, key expiry countdown, advertised subnet routes, and direct/relay indicators.
  - Quick action sheets: 1-tap copy IP, launch Ping, scan open ports, copy Tailscale SSH command (`ssh user@100.x.y.z`), or open HTTP web services in Mobile Safari.
- **Diagnostics & Network Utilities**:
  - **Live Socket Ping**: Measures exact round-trip latency in milliseconds over TCP/SYN socket probes with packet loss %, min/avg/max statistics.
  - **Port Scanner**: Checks SSH (22), DNS (53), HTTP (80), HTTPS (443), RDP (3389), Home Assistant (8123), Plex (32400), and Portainer (9000).
  - **Worldwide DERP Benchmark**: Tests latency against all 17 global Tailscale DERP relay regions (Frankfurt, New York, London, Tokyo, Singapore, Sydney, Warsaw, etc.) and highlights the fastest relay.
  - **WireGuard Configuration & QR Generator**: Generates clean `wg0.conf` configuration blocks and renders crisp QR codes via embedded Nayuki `qrcodegen` for scanning on other devices.
- **Exit Nodes & Subnet Routing**:
  - Select active Exit Node for your device.
  - Inspect advertised subnet routers (`192.168.1.0/24`, `10.0.0.0/8`).
  - Copy Wi-Fi proxy settings for iOS 6 system networking.
- **Taildrop (P2P File Transfer)**:
  - Send photos from Photo Library directly to any active Tailnet machine.
  - Manage and inspect received files.
- **Authentic iOS 6 Skeuomorphic Design**:
  - Textured navigation bars, metallic segmented controls, embossed typography, and custom status pills.
  - Dark mode and light mode toggle.
  - Full English (`en`) and Czech (`cs`) localization.

---

## Download

| Device | Package |
| --- | --- |
| iOS 5.0–10.3, 32-bit (`armv7`, iPad 2, iPhone 4S, iPhone 5, …) | `Tailscale-<version>.ipa` or `com.ios6.tailscale_<version>_iphoneos-arm.deb` |
| iOS 14–17, 64-bit rootless jailbreak (palera1n, Dopamine) | `com.ios6.tailscale_<version>_iphoneos-arm64.deb` |
| iOS 14–17, 64-bit TrollStore | `Tailscale-<version>-arm64.ipa` |

---

## Installing on the Device

2. Install **Tailscale** from the Networking section.
3. Or manually copy `.ipa` to your device and run `ipainstaller -f Tailscale.ipa` (or `dpkg -i` for `.deb`).

---

## Building (GitHub Actions & Theos)

The build runs on GitHub Actions using `.github/workflows/build.yml` with Theos and the iOS 9.3 SDK (`armv7`) and iOS 16.5 SDK (`arm64`):

```powershell
$env:GH_TOKEN = 'github_pat_...'
.\tools\gh-push.ps1 -Repo user/tailscale-ios6 -Message "Update client"
.\tools\gh-build.ps1 -Repo user/tailscale-ios6 -Download -Install
```

---

## Project Layout

- `src/Model/` – `TSNode`, `TSAccount`, `TSDERPRegion`, `TSSettings`
- `src/Net/` – `TSTLSSocket` (Mbed TLS), `TSHTTPRequest`, `TSClient`, `TSDiagnostics`
- `src/UI/` – `TSTheme`, `TSTabBarController`, `TSNodesViewController`, `TSNodeCell`, `TSNodeDetailViewController`, `TSDiagnosticsViewController`, `TSExitNodesViewController`, `TSTaildropViewController`, `TSSettingsViewController`, `TSLoginViewController`
- `src/Util/` – `TSModern`, `TSLegacyCompatibility`, `TSFoundationCompatibility`
- `vendor/` – Mbed TLS glue, Nayuki `qrcodegen`
- `Resources/` – `Info.plist`, `cs.lproj`, `en.lproj`

---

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
