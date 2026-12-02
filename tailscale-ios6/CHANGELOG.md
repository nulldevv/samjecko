# Changelog

## Unreleased

- Avoid setting translucency through UIAppearance on iOS 7 during startup; keep styling actual bar instances. Device confirmation remains pending.

## Unreleased — 2026-11-16

- Reject experimental tunnel startup before route changes; report the missing VPN implementation instead of a false connection. #155 remains open.
- Explain Headscale management API keys versus node preauth keys in Czech and English, including HTTP 401/403 guidance. #156 node enrollment remains open.
- Verify official Tailscale API and DERP-map server certificates with the bundled CA roots; preserve existing custom-backend behavior pending explicit trust settings.
- No package version change or device validation.

## [0.1.0] - 2026-10-30

### Initial Release
- **Tailnet Management & Machine Explorer**:
  - Full machine list with online/offline status pills, OS icons (Apple, Linux, Windows, Android, Synology/Server, BSD), Tailscale IPv4 and IPv6, and MagicDNS hostnames.
  - Multi-criteria filtering (All, Online, Exit Nodes, Shared) and live search bar.
  - Detailed machine view with key expiry countdown, advertised subnet routes, DERP relay status, and authorization controls.
- **Diagnostics & Network Tools**:
  - Built-in socket Ping utility with live RTT measurement, min/avg/max latency, and packet loss tracking.
  - Asynchronous TCP port scanner for common services (SSH, DNS, HTTP, HTTPS, RDP, Home Assistant, Plex, Portainer).
  - Global DERP Speedtest benchmarker: test latency against all 17 Tailscale DERP regions worldwide.
  - WireGuard configuration generator (`wg0.conf`) with live rendered QR code for instant mobile profile import.
- **Exit Nodes & iOS 6 Traffic Routing**:
  - Interactive Exit Node selector.
  - Built-in Wi-Fi Proxy configuration assistant to route iOS 6 Safari, App Store, and app traffic through any Tailscale exit node without NetworkExtension.
- **Taildrop**:
  - Peer-to-peer file and photo sharing directly between iOS 6 and any node on the Tailnet.
- **Multi-Backend Support**:
  - Native support for official Tailscale SaaS (`api.tailscale.com`), self-hosted Headscale (`/api/v1`), local daemon (`/localapi/v0`), and built-in Demo preview mode.
- **Legacy & Modern Architecture**:
  - armv7 legacy package for iOS 5.0 - 10.3.
  - arm64 rootless package for iOS 14.0 - 17+ (palera1n, Dopamine, TrollStore).
  - Modern TLS 1.2+ engine powered by embedded Mbed TLS 3.6.7.
  - Full Czech (`cs`) and English (`en`) localization.
