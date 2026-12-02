# Vidbox 0.1.0 verification — 2026-10-29

## 0.1.1 — iOS 5 compatibility

Built `a68387335721797c107ee16f32c5ba964c6a86e9`, run `40876875929`. Minimum OS is 5.0 in the armv7 Mach-O, Info.plist and package dependency. Strict API availability checks passed; the Foundation selectors provided by our compatibility module have matching iOS 5 declarations. There is no static dependency on UIRefreshControl. Package resources and executable maintainer scripts were validated.

On iPad 2 / iOS 6.1.3: backported collection operations passed their checks; the forced iOS 5 refresh path displayed a working native Refresh control and loaded 50 catalog entries with WebP posters. The new binary streamed video normally (native playback state Playing, loaded/ready, advancing position, nonzero dimensions). iOS 5 was not physically tested. This validates the package and fallback implementation, not a physical iOS 5 installation.

0.1.1 DEB SHA-256: `6f178d7c38f4d013cc1948897a58d82686efa319d592999d2b4ba27731c6b742`. Published to the Cydia repository with Czech/English compatibility notes and one RSS update; other package records preserved.

Built commit `58ff96c2c4549fdea941f9abda5eab34b3645e8a`, GitHub Actions run `40864979017`. Successful build and installation on iPad 2, iOS 6.1.3.

- Native TLS with certificate verification and bundled CA certificates: passed.
- Movies: 50 catalog entries, WebP posters, pagination link: passed.
- Search: Pulp Fiction returned one matching entry; description and 12 provider links parsed: passed.
- Series: 50 catalog entries; sampled show had 9 episodes; episode endpoint returned 12 providers: passed. Actual episode video playback was not tested.
- Watchlist insertion/removal: passed with isolated test storage.
- Movie playback: xpass public response decoded, 19 backup sources offered; first source opened in the native player. Audio and video media flags were both present. A physical screen capture confirmed visible video; playback time advanced, seeking to 180 seconds worked, and subsequent playback/resume advanced beyond 398 seconds. Audio was not independently listened to.
- Normal UI handler path (Play → source list → first source → native player): passed. Detail text wrapping verified by screenshot after the layout correction.
- Final package installed successfully. Its maintainer scripts are executable with LF line endings; archive uses gzip control and LZMA data compatible with the device's dpkg.
- Test history/resume entry removed, opt-in diagnostics marker removed, app reopened at its catalog.

DEB SHA-256: `c137fcd33c8ac02392967bad8a1350acf765dfa0e1aff553bb5a4ffa0a2660aa` (571262 bytes).

Limits: native playback integrates Quasar/Theta (xpass) only; not every backup is guaranteed to support old hardware. No Crate Key synchronization, downloads, subtitle selection, or other embed integrations. iOS 6–10 is the declared package range; only iOS 6.1.3 was tested physically. Cydia publication has not been performed.
