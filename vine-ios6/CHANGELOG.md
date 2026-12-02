# Changelog

## Unreleased

- Keep the full configured timeout on pooled HTTP connections; reject truncated responses and prevent implicit transport replay of non-safe requests after disconnects.

## 0.3.0 (2026-10-29)

- Real social writes: likes/unlikes, comments/deletion, revines/unrevines, follow/unfollow and profile editing.
- Native camera/library publisher, six-second MP4 conversion, required thumbnail upload and confirmed public
  publication through diVine's official Keycast/Nostr/Blossom services. Profile-photo upload and owned-video deletion.
- New login requests write authorization. Existing read-only sessions must sign out and in again.
- Per-account acknowledged-event caching keeps uploads, comments and profile edits visible during indexing delays
  and permits immediate undo. Follow updates preserve contact hints and refuse incomplete snapshots.
- On-device neutral video export/upload/publication/deletion, live social writes/undo, unchanged-content profile
  and follow writes, and native auth tests verified. No original Vine IPA is distributed.

## 0.2.0 — development

- Refresh the signed-in profile instead of retaining its initial empty metadata for ten minutes. Use exact
  follower/following list totals when diVine's summary counters lag behind.

- Real diVine email/password login through the official headless Keycast API, OAuth PKCE S256 and explicit
  identity checks. Login failures are no longer disguised as guest success.
- Read-only permission, Keychain session storage, rotating refresh tokens and explicit local logout.
- Native Vine receives only an opaque local session key. Passwords and Keycast tokens are excluded from debug
  form/parameter output. Account creation and recovery stay on the official diVine website.
- Own profile and a home feed from followed diVine accounts; guest viewing remains available using
  `guest@revine.local` with any password. English and Czech help/errors.
- Vine 2.2.1 (build 169, original server addresses): startup, original login form, guest login/feed and logout
  checked on iPad 2 / iOS 6.1.3. Real account login succeeded; after the profile refresh fix, the user confirmed
  the profile and following count. The intended web-profile npub exactly matches the authenticated identity.
  This verifies login/profile compatibility for #95/#101; social writes/uploads remain unavailable.
- Isolated native authentication tests use a mock network and a separate temporary Keychain service.

## 0.1.0 (2026-10-16)

- First version: Vine 2.5.1 shows diVine's content. Guest sign-in (any e-mail and password), home (the most engaging
  classic Vines), popular, profiles with the original Vine colours, user posts, followers/following, comments, likes
  and revines lists, hashtags, search, channels (Classic Vines, New on diVine, diVine's categories) and the Explore
  page.
- Archived Vines whose video is missing on diVine are left out of the feeds (checked side by side in a fraction of
  a second, remembered across launches).
- Actions that need an account (like, comment, follow, revine, post) are refused, with a notice saying why (Vine
  itself would undo them silently). The push token and the profile colour of the Messages onboarding pass quietly.
- People search lists only people with videos.
- Display names written in "mathematical" Unicode letters (𝖆𝖇𝖈), which iOS 6 shows as boxes, become plain letters.
- Facebook's 2014 app-event reports (with the advertising id) are blocked like the other dead analytics services.
- The tweak's texts follow the language of the device (Czech or English), not Vine's English.
- Conflicts with VineRedirect (bag.xml.vineredirect): it rewrites Vine's addresses to an unset server, which broke
  every feed and the Explore page.
- English and Czech texts.
- Tested on an iPad 2 with iOS 6.1.3: sign-in, home feed with playing videos (classic 480x480 and new 1080x1920),
  Popular now, channels and hashtag channels from Explore, profiles, post detail, comments, likes and followers
  lists, people search, Activity, Messages.
- Known: iOS 6's media server (mediaserverd) sometimes crashes when a channel opens two feeds at once; it restarts by
  itself and the video plays again.
