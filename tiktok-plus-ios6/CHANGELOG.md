# Changelog

## Unreleased

- Open My profile through authenticated account-ID validation, and retain verified secUid/avatar metadata when session refresh omits it.

- Keep required media headers for same-origin HLS resources without forwarding account credentials to other origins, and keep guest proxy entries separate from authenticated ones.

- Resolve HLS segment references against the final playlist URL after CDN redirects, including extensionless manifests and nested playlists. Preserve initialization-segment references.

## Unreleased (2026-11-16)

- Slow reused connections keep the configured read timeout. Truncated Content-Length/chunked responses now fail instead of being reported complete; writes cannot be retried through the pooled exchange path (#130 and playback reports).
- Cookie-Editor exports containing empty preference cookies no longer invalidate an otherwise valid session; empty authentication alone still fails (#154).

- Search follows empty pages with an advancing cursor and keeps the search ID when later replies omit it. After creator-only pages, it can still try video search; automatic pagination is bounded and does not restart grids that already contain videos (#111/#136/#142).
- Session import has a 45-second overall deadline, keeps Cancel available, restores controls on failure, and ignores late replies from cancelled imports. Cancel avoids an iOS 7-only array selector (#154).
- Host search-policy scenarios pass. Live TikTok search/session acceptance and device UI testing remain outstanding; these reports are not marked closed.

## 0.5.7 (2026-11-07)

- Keep search and collection cards whose playback formats need to be resolved when opened.
- Follow the returned search offset past up to two pages without video results, while keeping creators already returned.

## 0.5.1 (20) — 2026-10-27

- #69: reject conflicting account cookies, choose the newest pending session file, require matching account/profile identity, and ignore stale validation replies during account import.
- #76: likes while signed out show a brief non-modal message instead of a blocking sign-in alert.
- #77 (also reported for original TikTak): visible Sign in control on the main feed and in its menu; modal login can be cancelled. Original TikTak is unchanged.
- Direct TikTok browsing without a helper remains available; #15’s separate Douyin-client request is not implemented.
- Compiled only, with no device, runtime or fixture tests by request. Real TikTok write-action restrictions remain.

## 0.5.0 (19) — 2026-10-24

- Connect directly to TikTok without a helper server. Verify imported sessions against TikTok and store them in the device Keychain; delete the pending import after secure storage.
- Verified on iPhone: personal For You/Following, reading liked videos, public playback and account identity. Preserve local saved posts across updates.
- Add searchable local history/saved lists, named collections, Watch later, favorite creators/sounds, feed filters, seeking, speed controls and a sleep timer; retain Czech/English and the classic iOS 6 appearance.
- Separate the real TikTok heart from local saved posts. Direct action requests require explicit server acknowledgement and never replay a POST automatically. Preserve failed comment drafts in memory.
- **Known limitation:** real video likes remain blocked by TikTok device verification. Follow/unfollow, comment/reply publishing, comment likes and deleting own comments are not confirmed working. No notifications, uploads or direct messages.
- Keyword search was refused in hardware tests; hashtag/sound/LIVE/photo availability is not universally verified or guaranteed.
- Both architecture builds passed. Final build19 runtime: 129 parser/protocol checks, Keychain roundtrip and isolated native P-256 sign/verify/tamper tests passed on iPhone X / iOS16.7.16. Final legacy artifact was CI-checked; earlier iPad2/iOS6.1.3 checks covered public playback and local features.
- Compatibility: iOS6–10 armv7; arm64 IPA iOS14+ and rootless package iOS15+. Rounded icons checked in CI. No iOS5 support.

## 0.4.0 (2026-10-17)

- TikTok Account Login (Method A): sign in by dropping `ttsession.json` or `ttcookies.json` into the app's Documents directory via iTunes File Sharing, Filza, or iFile.
- Personal Feeds: switch between your personal "For You" feed, "Following" feed, and the taste-based recommendation feed directly from the feed selector.
- Profile & Activity: view your profile info, avatar, liked videos, and notifications list with direct navigation to interactions and videos.
- TikTok Interactions (Experimental): opt-in write actions allowing you to like videos (double-tap or hold menu), follow creators from profile pages, and submit comments.
- Safety & Privacy: sensitive authentication cookies stay strictly secured on the Pi helper and never touch the device; all write actions are guarded by human-pace delays and require explicit opt-in in Settings.

## 0.3.1 (2026-10-14)

- Web links in texts are tappable: in a video's caption (next to its #hashtags and @mentions), in comments and
  replies, in a creator's bio and link, in a hashtag's description. A TikTok link opens in TikTak; a link to YouTube,
  Twitch or Kick opens in Tubie, Twitcher or Kicker when that app is installed; on iOS 6 any other link asks whether
  to open it in Safari or in Surfari, iOS 7 and newer open Safari at once. A text with several links lists them first.
- The video's hold menu lists Safari and Surfari (when installed) side by side on iOS 6; on iOS 7 and newer it has
- The iOS 6 package now declares iOS 6.0 up to 10.x, so it is no longer offered to 64-bit devices with a rootful
  jailbreak; the arm64 package stays iOS 15 and newer.

## 0.3.0 (2026-10-14)

- A second build for 64-bit devices with iOS 14–17 (iPhone X and newer), from the same source tree: the `.deb` with
  `iphoneos-arm64` in its name for rootless jailbreaks (palera1n, Dopamine; it installs into `/var/jb`) and
  `TikTak-<version>-arm64.ipa` for TrollStore. Tried on an iPhone X with iOS 16.
- On iOS 7 and newer the app draws the glossy iOS 6 bars, bordered bar buttons and rounded grouped tables itself,
  stays in light mode and opens its screens full screen, so it looks the same as on the iPad 2. The feed's controls,
  the live player and the pages keep clear of the notch and the home indicator; a swipe up for the next video is not
  taken for the home gesture.
- The 32-bit build gets the same look on devices with iOS 7–10.

## 0.2.1 (2026-10-14)

## 0.2.0 (2026-10-05)

- Search (the magnifier on the feed): TikTok's suggestions while typing, recent searches, results as videos,
  creators, hashtags and sounds; `#name` and `@name` open the hashtag or the creator at once
- #hashtags and @mentions in a video's caption are tappable; a hashtag's page shows its counts and its videos
- Sounds: the music line and the spinning disc open the sound's page - hear it, see the videos that use it
- Creator pages are full pages now (they slide in from the side, with Back): following, followers and likes, bio,
  link, and their posts page on as you scroll; swipe a video to the left for its creator
- Comments slide up from the bottom over the video (it plays on), with pictures, names, time and likes
- TikTok's captions over the videos that have them (your language when TikTok translated it); on/off in the hold
  menu and in Settings
- At the first start, pick a few topics so the feed hits the mark from the first videos (Settings: Pick topics)
- Videos opened from a page (a hashtag, a sound, a profile, search) play on into that page's next videos
- Auto-advance is off by default (the video loops until you swipe); the button with the two arrows is gone - "Open
  in Surfari" is in the hold menu next to "Copy link"
- Fixes: a video that ran out of data on slow Wi-Fi now plays on by itself; the feed no longer jumps back when it
  loads more videos during a swipe; a video comes back where it was after a profile or a live stream
- New icon: a note
- The helper (`pi/tikie_server.py`) has /search, /suggest, /tag, /sound and /posts, captions and comment pictures

## 0.1.0 (2026-10-04)

First version, in English and Czech. Named TikTak (it was Tikie while it was being built).

- A vertical, full-screen "For You" feed: videos from all of TikTok's Explore topics, picked by a taste the app
  learns on the device (watch time, saves, "Not interested"; it keeps trying new topics). No following, no preset
  creators. "What it learned" shows the topics, likes and dislikes and can forget them; videos can be limited to
  chosen languages; fresh videos are preferred
- Starts at once (the next video is buffered ahead), double tap saves, hold for a menu (2x speed, Not interested,
  copy link), drag along the bottom edge to seek
- Photo posts (slideshows), comments with their replies, creator profiles with their posts
- Landscape iPad: the comments sit beside the video
- TikTok LIVE: a list of live creators, the LIVE badge on a creator's picture, their profile and live links; the FLV
  stream is repacked on the device into HLS (and pulled again whenever TikTok's CDN ends it)
- Links: `tiktak:open?url=` (also `tikie:`), "Open a link"; Surfari offers TikTok links to TikTak
- Save videos for yourself
- Video streams straight from TikTok's CDN through the app's own TLS layer; the Pi helper only finds the videos
- Needs its helper (the `tikie` service, yt-dlp) on your own server; set its address and key in Settings
