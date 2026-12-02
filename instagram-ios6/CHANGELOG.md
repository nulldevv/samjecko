# Changelog

## Unreleased

- Refresh signed video URLs on existing Reels rows when a network page overlaps cached posts, allowing failed playback to retry the fresh address without duplicating rows.

- Apply completed Direct reactions to the current message after a realtime update replaces its model; preserve other participants’ reactions and clear the pending control state.

- Preserve a failed Direct text as a copyable bubble when a newer draft is already being typed; show “Failed” / “Neodesláno”. An empty composer still receives the original text for manual retry.

- Keep acknowledged Direct message echoes visible until their matching server copy arrives, instead of silently removing them after two minutes. Show “Unconfirmed” / “Nepotvrzeno” while history confirmation is still missing.
- Restrict fallback matching without a client context to messages of the same type within two minutes, preventing later identical text from consuming an older pending message.

## 0.3.21 (2026-11-07)

- Resolve the Objective-C startup dependency across iOS versions where the system library providing it changed.

## 0.3.20 (2026-11-07)

- Fix the Objective-C library dependency that could prevent the app from launching on iOS 5.

## 0.3.19 (2026-11-07)

- Continue through empty Reels pages when Instagram provides a new cursor. Stop repeated cursors and retry interrupted pages when swiping at the end.

## 0.3.18 (2026-11-07)

- Give reused connections the full request timeout on slow networks. Reconnecting a pooled socket no longer automatically resends a POST.
- Detect a connection that closes before the complete response arrives.

## 0.3.12 (2026-10-28)

- New app icon: authentic iOS 6 skeuomorphic saddle leather camera with brushed gunmetal plate, sapphire optical lens and 2012 tactile details.

## 0.3.11 (2026-10-28)

- Fix outgoing Direct text messages disappearing or showing as unsent to the recipient: text broadcasts now synchronize `client_context`, `mutation_token` and `offline_threading_id` (standard 19-digit mutation tokens) and include CSRF tokens so Meta's Iris sync engine persists the messages in the chat history.

## 0.3.10 (2026-10-26)

- Hearts sit in a small glossy reaction bubble attached to the message. A single heart stays compact; multiple reactions show a count.
- Ogg Opus voice messages decode to a temporary WAV directly on the device, including iOS 5–10. Decoding and downloads are bounded, cancellable and cleaned up when playback stops.
- Refreshed voice URLs replace expired ones, and stopped players cannot display a delayed failure alert.
- Voice Play and reaction buttons consume their own taps so parent message gestures cannot immediately stop playback or accidentally toggle a like.

## 0.3.9 (2026-10-26)

- iOS 5–10 legacy build, with missing Foundation collection selectors supplied on iOS 5. The iOS 6 look remains on both architectures.
- Direct restores the account ID from the active session at launch and updates open conversations when the server refreshes it. Own messages keep their outgoing bubble and Unsend action (#81).
- Heart reactions: double tap or hold a message to like/unlike it; confirmed reactions show a heart and count. Incoming reactions refresh with the conversation (#81).
- Instagram rate limits and spam restrictions pause authenticated HTTP requests across screens and app restarts, honoring Retry-After. This reduces repeated requests after refusal; it cannot guarantee an account will never be restricted (#63).
- Cross-host redirects remove cookies and CSRF headers as well as authorization.

## 0.3.8 (2026-10-16)

- Signing in to an account where Instagram asks to "approve the login on another device": the app now chooses "send a code" (to your e-mail or by text message) instead, so you can finish the sign-in with the code here rather than waiting on another phone. When no code option is offered, the alert says so with details.

## 0.3.7 (2026-10-16)

Ideas from the testers.

- Hold a message in a chat for its menu, as in iOS 6 Messages: Copy, Reply, Save (a photo or video) and Unsend (your own messages, gone for everyone after a question). A reply goes out as Instagram's reply, and replies are shown with a line of what they answer.
- The sounds of iOS Messages when a message comes in or goes out, while the app is on screen; Settings > Sounds turns them off. The ring/silent switch silences them as it does Messages'.
- Save to Photos on the "Send to" screen of a post or a reel (all pictures and videos of it), and in the menu of a photo or video in a chat.
- Settings > Appearance: the dark look or the light one.

## 0.3.6 (2026-10-16)

- The code that confirms a sign-in from a new device: the alert now says where Instagram sent it (the e-mail address or phone number, masked as Instagram shows it), so it is clear which inbox to look in. When Instagram does not name it, the alert says "by e-mail or text message" as before.
- Tried by a tester on an iPhone 4S with iOS 6.1: signing in with a two-factor code works.

## 0.3.5 (2026-10-16)

For the accounts that still could not sign in with 0.3.4 ("Instagram wants a code for this sign-in, but the next step didn't open"): some accounts, private ones among them, get an answer from Instagram that does not depend on the password.

- When Instagram's answer leads nowhere the app knows, it signs in once more the way Instagram's current Android app does: the login homepage first (its account access context), the attestation step, the token preflight, then the password request in its current form.
- When Instagram sends a sign-in back to its older login (CAA_LOGIN_FALLBACK), the app goes there, as instagrapi does; that answer says the reason in plain words (a wrong password, two-factor authentication, a security check) or signs in.
- A failed sign-in now shows details under the message: the screens Instagram's answer led to and the step that failed, no account data. A screenshot of the alert tells what went wrong.
- More of Instagram's wordings for a wrong password are recognised.

## 0.3.4 (2026-10-16)

A fix for signing in to accounts Instagram asks a code for.

- Signing in to an account Instagram wants a code for (two-factor authentication, or the code it sends to confirm a sign-in from a new device) opened the app without a session, and every screen said "Your session expired". The app now asks for the code, from the authenticator app, a text message or the e-mail, on Instagram's current sign-in screens, and opens only with a session.
- When Instagram ends a session, or the app has none, it goes back to the login screen once with Instagram's reason and the HTTP status, whatever status Instagram answers with.
- A logout the keychain does not take no longer brings an old session back, and a session token cut by an older version counts as no session.

## 0.3.3 (2026-10-16)

- When the home feed cannot load, the screen now says why under "Couldn't load the feed." (Instagram's own words or the network error), so a screenshot tells what went wrong.
- Everything of 0.3.2: the sign-in fix for "Your session expired" on every screen.

## 0.3.2 (2026-10-16)

A fix for signing in.

- Signing in could end in "Your session expired" on every screen. The session token was read out of Instagram's reply only up to the first character Instagram writes escaped (a "/" or the "=" at its end), and an older token kept by another install of the app could win over the new one. The token is now read whole, checked with Instagram before the app opens, and kept where it is read back from.
- A session Instagram ends (signed out on another device, a password change) now leads back to the login screen once, with Instagram's reason, instead of an app whose every screen says the session expired.
- The arm64 build's live connection has been tried on an iPhone X with iOS 16: it connects.

## 0.3.1 (2026-10-16)

Direct over Instagram's live connection. Tested on an iPad 2 with iOS 6.1.3.

- New messages arrive the moment they are sent (in about two seconds), the way the official app gets them: over Instagram's own live connection instead of asking every few seconds. The open chat, the list of chats and the badge on the Direct tab all update at once.
- Typing: a bubble with three dots in the chat while the other side types, "Typing..." in the list of chats.
- "Seen" under your last message appears as soon as they have read it, and a message they unsend disappears.
- Fewer requests: while the live connection is up, the chat, the list and the badge only check every 1.5, 3 and 10 minutes, as a safety net. Without the connection (or if Instagram refuses it) everything updates as before.
- The connection is open only while the app is on screen; it comes back by itself when you return to the app or the network does.

Good to know:

- Instagram may slow down or restrict an account used from an unofficial client.
- The arm64 build (iOS 15 and newer) is the same code, but its live connection has not been tried on a device yet.

## 0.3.0 (2026-10-16)

Direct grows up, and the first version in the repository. Tested on an iPad 2 with iOS 6.1.3.

- New messages show up on their own: an open chat asks every few seconds (less often while nothing comes), the list of chats every 15 to 60 seconds, nothing while the app is in the background. A red badge on the Direct tab counts the unread chats.
- Read receipts both ways: an open chat counts as read (the sender sees "Seen"), and "Seen" appears under your last message once they have read it.
- Photos and voice messages are sent again: Instagram retired the old way, they go through its new upload now. Photos from the camera or the library, voice messages up to a minute.
- Photos and videos from the chat's camera: "keep in chat" ones show in the chat, "view once" and "allow replay" ones open full screen with a tap, and the sender sees they were opened.
- Calls in a chat's history: one line per call, a missed call in red, the length of a call.
- Follow requests to a private account in Activity, message requests above the chats: accept or delete.
- Highlights on profiles, under the bio, played like stories.
- @names, #hashtags and links in captions, comments, bios and messages open the profile, the tag's posts or the post; the people tagged on a photo; mentions on stories.
- A post can be sent into a chat (the paper plane), its link copied or shared.
- Stories: the ones seen turn grey and move to the end, the picture at the top opens the person's profile.
- Reels: the creator's profile, the comments and the post open with a "Reels" back button and the video plays on; on newer iPhones the close button and the controls keep clear of the notch.

Good to know:

- Instagram may slow down or restrict an account used from an unofficial client.
- Calls themselves are not possible: Instagram's calling is a closed system.
- The arm64 build (iOS 15 and newer: the rootless DEB and the TrollStore IPA) has not been tested on a device yet.

## 0.2.0 (2026-10-15)

The rework after the first day with a real account. Tested on an iPad 2 with iOS 6.1.3.

- The look of iOS 6 on every screen: dark linen, list rows with etched lines and the blue selection, glossy chat bubbles with tails, posts as the app looked in the iOS 6 days (a glossy header with the time, glossy Like and Comment buttons), glossy story rings, a profile with a framed picture and the counts in a glossy box, the name in script lettering. Every glyph is drawn: no emoji anywhere in the interface.
- A new icon: a camera lens on brushed graphite.
- Quicker: the first page of the feed, explore, activity, messages and reels is kept and shown at once on the next start while the network freshens it; the suggestions load alongside the timeline; replies are parsed off the main thread. (Most of the waiting is Instagram's server: 4 to 9 seconds for the timeline, explore and reels of a new account.)
- Stories: only people with a story to show (Instagram fills the tray of a new account with follow suggestions); video stories play.
- Reels: the real reels feed in a full-screen player, one video per screen, swiped up and down.
- Direct: voice messages play and show their progress; a tap on a picture or a name opens the profile; hearts and shared posts.
- Profiles: the real follow state (Following, Requested), a private account's follow request.
- Instagram's security check ("challenge required") can be passed in the app, with a code by e-mail or text message.
- Login through Instagram's current sign-in, with the password encrypted the way the app does it.

Good to know:

- A private build: not for redistribution.
- Instagram may slow down or restrict an account used from an unofficial client.
- The arm64 build (iOS 14-17: the rootless DEB and the TrollStore IPA) has not been tested on a device yet.

## 0.1.0 (2026-10-14)

First version: sign-in, feed, stories, profiles, likes, comments and direct messages, in English and Czech.
