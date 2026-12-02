# Changelog

## Unreleased

- Resolve HLS segment references against the final playlist URL after CDN redirects, including extensionless manifests and nested playlists. Preserve initialization-segment references.

- Keep the full configured timeout on pooled HTTP connections; reject truncated responses and prevent implicit transport replay of non-safe requests after disconnects.

