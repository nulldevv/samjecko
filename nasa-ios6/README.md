# NASA app 3.12 for iOS 6, revived

[Česky](README.cs.md)

The official NASA iOS app, version 3.12 (2013, iOS 5.0+, armv7), brought back to life on iOS 6. NASA's mobile
backend (`mobile.arc.nasa.gov/public/iexplore/scripts/v15/*.php`) only redirects to https today, with a certificate
a 2012 device does not trust, and most of its scripts are gone, so the original app shows nothing at all.

This project does two things:

1. **patches the app binary** so that every `mobile.arc.nasa.gov` URL (and a handful of other hard-coded addresses:
   NASA TV playlists, the Third Rock stream, YouTube pages, APOD) points at `nasa.example.com` over plain http.
   Nothing else in the binary changes; the strings are rewritten in place (every replacement is shorter);
2. **runs a replacement backend** (`proxy/nasa_proxy.py`) that answers the app's old "v15" API with today's data.

releases. The app itself is NASA's work and is English only; it is not affiliated with NASA.

## What works

| Section | Source today |
|---|---|
| Missions, countdowns, mission pages | NASA's live `getmissions.php` (86 missions), WebP banners converted to JPEG, detail pages built by the proxy with the latest news about the mission |
| Images (APOD, NASA Image of the Day, other sources), favourites, bookmarks | NASA's live `getimagesv2.php` and image files, rewritten to http |
| Videos | YouTube channel feeds of NASA, Goddard, JPL, Johnson, Kennedy, Ames, Glenn, NASA Science, Chandra, Airborne, Little SDO; durations from Innertube; playback as 360p MP4 through the ytdlp helper and the proxy |
| News & Features (Top Stories, Breaking News, topics) | nasa.gov WordPress REST API and RSS; articles rendered as light pages for the old web view |
| Featured | nasa.gov image articles |
| NASA TV | the public HLS stream (720p, H.264 baseline/main/high), playlists and segments relayed over http |
| Third Rock Radio | the AAC stream relayed with ICY metadata (song titles) |
| Centers | a built-in list of NASA centers with coordinates for the map |
| Solar system | Wikipedia summaries and NASA's planetary fact sheets, re-served over http |
| ISS tracking map | NASA's live `orbiters.txt` (TLE) |
| Programs (Launch Services Program) | short pages built from nasa.gov news |

## What does not work

* **Tweets**: Twitter has no free API any more; the section stays empty.
* **ISS sighting predictions** (`getpassesjson.php`) and the Launch Services Program feeds: NASA no longer publishes them.
* The "NASA website" button and links out to today's nasa.gov pages: those sites need a modern browser (use Surfari).
* Sharing to Facebook/Twitter, the old URL shortener.

## How the pieces fit

```
NASA.app (patched)  --http-->  nasa.example.com  (Cloudflare tunnel / LAN)  --->  nginx on the Pi  --->  nasa container :8731
                                                                                                        |-- https --> mobile.arc.nasa.gov (missions, images)
                                                                                                        |-- https --> nasa.gov wp-json + RSS (news, features)
                                                                                                        |-- https --> youtube.com feeds + Innertube, ytdlp helper (videos)
                                                                                                        |-- https --> ntv2.akamaized.net (NASA TV), rfcm.streamguys1.com (radio)
```

* `tools/patch-binary.ps1` rewrites the strings in the decrypted binary (listed in the script).
* `tools/make-deb.ps1` fakesigns it with `ldid -S` on the Pi and builds the deb with `dpkg-deb -Zgzip` (the dpkg of iOS 6 reads gzip, not xz).
* `tools/deploy-proxy.ps1` uploads `proxy/`, builds the container and installs `nginx/nasa.conf`.
* `packaging/NASA.sqlite` is the app's prepopulated Core Data store with the old `iphone22.arc.nasa.gov` URLs rewritten.

The public hostname `nasa.example.com` must exist in the Cloudflare tunnel (same target as the other hostnames,
`http://127.0.0.1:80`); on the LAN a hosts entry pointing at the Pi works as well.

## Building

```
.\tools\patch-binary.ps1 -In <extracted IPA>\Payload\NASA.app\NASA -Out .\build\NASA.app\NASA
.\tools\make-deb.ps1
.\tools\deploy-proxy.ps1
```

`build/` must be a copy of the original `NASA.app` with the patched binary and `packaging/NASA.sqlite` dropped in
(see the scripts). The original IPA is not part of this repository.

## Support

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local setup

See BUILD-LOCAL.md for Python proxy setup and the external inputs needed for app patching. This is not a Theos application source tree.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
