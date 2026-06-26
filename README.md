# Video Grabber (personal, on-device iOS)

A small SwiftUI app that takes a YouTube or X/Twitter link and saves it to your
device as **.mp4** (video) or **.m4a** (AAC audio). For personal use only —
download your own content or content you have the rights to. This app cannot be
published to the App Store (Apple guideline 5.2.3) and is meant to be sideloaded
onto your own device.

## What works
- **YouTube** — via the YouTubeKit package (progressive MP4 up to ~720p; audio as M4A/AAC).
- **X / Twitter** — best-effort via the public syndication endpoint (direct MP4 variants).
- **Audio** — extracted on-device with AVFoundation, no ffmpeg.

## Known limits (by design)
- **>720p YouTube** needs muxing separate video+audio streams (ffmpeg) — not done on-device.
- **Other sites** (Instagram, TikTok, etc.) are not supported on-device. The
  `Extractor` protocol leaves a clean slot to add a yt-dlp backend later.
- Extraction occasionally breaks when YouTube/Twitter change things — bump the
  YouTubeKit package version, or check `TwitterExtractor`.

## Project layout
```
project.yml          XcodeGen spec — the source of truth for the Xcode project
Info.plist           File-sharing keys are already set here
Sources/             All the Swift code
Resources/           Asset catalog (app icon + accent colour)
```
The `.xcodeproj` is generated from `project.yml` (and is git-ignored). The
YouTubeKit dependency, the Info.plist file-sharing keys, the app icon and
signing style are all wired up already — no manual Xcode setup needed.

---

## Setup (one time)

### 0. Install Xcode
If you only have the Command Line Tools, install the full **Xcode** from the
Mac App Store, then run once:
```
sudo xcodebuild -license accept
sudo xcode-select -s /Applications/Xcode.app
```

### 1. Open the project
A `VideoGrabber.xcodeproj` is already included — just open it:
```
open VideoGrabber.xcodeproj
```
Xcode resolves the YouTubeKit package automatically on first open
(**File ▸ Packages ▸ Resolve Package Versions** if it doesn't).

> **Regenerating the project (optional).** The `.xcodeproj` is generated from
> `project.yml`. If you change source files, settings, or the package version,
> regenerate it with [XcodeGen](https://github.com/yonaskolb/XcodeGen):
> ```
> brew install xcodegen   # one time
> xcodegen generate
> ```

### 2. Sign & run on your iPhone
- Plug in your iPhone, select it as the run destination.
- Target ▸ **Signing & Capabilities** ▸ check "Automatically manage signing",
  pick your Apple ID team (add it under Xcode ▸ Settings ▸ Accounts if needed).
- Set a unique Bundle Identifier, e.g. `com.tonymyers.videograbber`.
- Press **Run** (⌘R). First launch: on the phone, trust the developer under
  **Settings ▸ General ▸ VPN & Device Management**.

### Cert lifetime
- **Free Apple ID:** the app stops launching after **7 days** — just re-run from
  Xcode to refresh.
- **Paid Apple Developer ($99/yr):** lasts **1 year**.

## Using it
Paste a link, choose Video or Audio, tap Download. When it finishes, tap
**Share / Save to Files** to drop it into the Files app, Photos, or AirDrop.
Files also appear automatically under **Files ▸ On My iPhone ▸ VideoGrabber**.
