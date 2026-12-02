# ReVine

A jailbreak tweak that connects original Vine to diVine, using its official Keycast login, Nostr relay and Blossom media service. No author-operated helper server is required. Tested with Vine 2.2.1 (original-host build 169) on iPad 2 / iOS 6.1.3. Vine 2.5.1 was tested with the earlier viewing-only release; the 0.3 write features were tested on 2.2.1.

## Supported in 0.3.0

- diVine email/password login, identity verification, Keychain sessions and token renewal; explicit guest login remains available.
- Public videos, profiles, search, channels, comments and personal following feed.
- Likes/unlikes, comments and owned-comment deletion, revines/unrevines, follow/unfollow, profile name/bio updates and profile-photo uploads.
- The central **+** camera button opens the native publisher. Record or choose a video, add a caption, then tap **Publish**. Videos are exported to MP4 and trimmed to six seconds. A thumbnail is generated and uploaded with the video. Publication is public.
- Owned-video deletion. Writes only report success after the relay acknowledges the exact signed event.
- Confirmed actions are retained locally per account so slow public indexing does not make recent comments, profile edits or uploads vanish, or prevent immediate undo.
- English/Czech help, errors and publisher interface.

## Installation and sign-in

1. Install your own compatible decrypted Vine IPA with AppSync/ipainstaller. ReVine does not distribute Vine. The tested 2.2.1 build retains api.vineapp.com, config.vineapp.com and media.vineapp.com. Trellis and other server-patched builds are not tested.
2. Install the ReVine DEB and restart Vine; no respring is required. It conflicts with VineRedirect because that tweak rewrites the original server addresses.
3. Choose **Already have an account? Sign in now** and enter your **diVine** email/password. Old Vine credentials do not work. Create/recover accounts on the official diVine website.
4. Existing read-only sessions must sign out and back in to authorize writes. Keycast's social policy excludes video upload authorization, NIP-22 comments and generic reposts, so this version requests `policy:full`. The client only signs its explicit supported event kinds. Read the permission explanation before signing in.
5. Guest viewing: `guest@revine.local` and any password. Guests cannot write.

## Privacy and behavior

Passwords are sent directly to login.divine.video over certificate-verified HTTPS and are not persisted by ReVine. OAuth uses PKCE S256 and validates the returned identity. Access/refresh credentials remain in the iOS Keychain with AfterFirstUnlockThisDeviceOnly accessibility; Vine receives an opaque local session ID. No Nostr private key is imported or exported. Public signed events and account-scoped display state are cached in app preferences; authentication tokens are not stored there. Logout removes the local Keychain session, not the server-side app authorization.

Uploads are sent to blossom.divine.video; public posts and social actions are sent to relay.divine.video. Failed or unconfirmed writes are not labeled successful. Network uncertainty can require checking diVine before retrying a publication. Nostr deletion requests do not promise erasure from every independent relay or cache.

## Limits

Direct messages, original Vine/Twitter/Facebook authentication and account recovery are not implemented. Profile photos use the **Change profile photo** control in the + publisher; the obsolete original media-upload service is not restored. diVine indexing may lag behind relay acceptance. Other clients' changes can take time to appear. Camera/library selection uses the original system picker; the end-to-end publication test used a neutral generated clip through the same native MP4 export and upload pipeline.

## Build and verification

Theos, iOS 9.3 SDK, armv7, deployment target iOS 6.0. GitHub Actions builds the tweak and an isolated native auth harness. See WRITE-VERIFICATION.md for verified operations and remaining test limits. No third-party IPA or account credentials are included.

ReVine is independent and is not affiliated with Vine, Twitter/X or diVine. Vine belongs to its respective owners. Existing license and third-party notices apply.

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
