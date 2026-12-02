# Changelog

## Unreleased

- Fix iOS 5 startup: resolve NSObject through the legacy system provider instead of requiring the class from libobjc as advertised by newer SDKs.

- Keep the full configured timeout on pooled HTTP connections; reject truncated responses and prevent implicit transport replay of non-safe requests after disconnects.

