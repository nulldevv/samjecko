# Changelog

## Unreleased

- Send large captured events through the existing loopback TCP collector instead of dropping them when they exceed the UDP limit. Keep the shared spool fallback.
- Complete partial socket writes when forwarding HTTP and CONNECT traffic, and stop forwarding after a write failure instead of silently losing bytes.
- Bound TCP capture reads by time and size; only accept a complete message terminated by EOF.
- Forward Content-Length uploads beyond the 256 KiB capture preview limit, including clients waiting for 100 Continue. Keep memory bounded and report full response byte counts independently of the stored preview.
- Forward `Transfer-Encoding: chunked` request bodies in the HTTP proxy (`PCChunkedRequest.h`), including chunk extensions and trailers, without swallowing bytes from the next pipelined request.
- Read spool history lines incrementally with a bounded buffer (`PCLineBuffer.h` in `PCCaptureStore.m`) so a line larger than the 512 KiB read chunk is skipped through its newline instead of stalling subsequent capture reads.
- Count the full NSURLConnection response even when only its first 48 KiB are kept; reset the preview if the connection receives a new response.

## 1.0.6 (2026-11-07)

- Record HTTP and HTTPS requests made directly through CFNetwork HTTP streams on ARMv7. Streamed uploads include request metadata without reading the application's body stream.

## 1.0.5 (2026-11-06)

- Give the legacy IPA its own app identity so it can receive captures from the Cydia hook on the same device as the Cydia app.

## 1.0.4 (2026-11-06)

- Capture legacy WebKit request URLs, methods, and available headers and bodies, including requests from Safari on iOS 6.

## 1.0.0 (2026-10-28)

- Initial release of **PCAPiOS** for **iOS 5.0 – 10.3.4** (`armv7`) and **iOS 14 – 17+** (`arm64`).
- Added `PCAPiOSHook.dylib` MobileSubstrate tweak for automatic in-process `NSURLConnection` and `NSURLSession` request/response capture across installed apps.
- Added local HTTP & HTTPS `CONNECT` proxy server (`127.0.0.1:8888`) with TLS `ClientHello` SNI and version parser.
- Added automatic URL Query argument, POST form/JSON/multipart argument & value, Cookie, and Link extraction.
- Added Request Composer & Replay over embedded **Mbed TLS 3.6.7** (`TLS 1.2`).
- Added Host Rewrite Rules for redirecting defunct legacy app domains.
- Added `.pcap` (Wireshark / PCAPdroid), `.har` (HTTP Archive 1.2), `.json`, and `cURL` export.
