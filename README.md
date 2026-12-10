# UYT Music — YouTube Music desktop player for macOS

UYT Music is an unofficial **YouTube Music app for Mac** with a native SwiftUI catalog, a floating mini player, and a colorful music visualizer. Browse personalized recommendations, albums, artists, and playlists, then keep listening while you work in other apps.

[Download for Mac](../../releases/latest) · [See screenshots](#screenshots) · [Build from source](#build-from-source) · [Report an issue](../../issues/new)

## Screenshots

### Native Home and music catalog

![UYT Music Home on macOS with personalized recommendations, song and album filters, and the playback bar](docs/screenshots/home.jpg)

### Expanded music visualizer

![UYT Music expanded visualizer with layered color waves and Playback Sync selected](docs/screenshots/visualizer.jpg)

### Floating mini player

<img src="docs/screenshots/mini-player.jpg" width="448" alt="UYT Music floating macOS mini player with an orbital visualizer, track controls, and a seek slider">

The screenshots show the current source build. The downloadable release may have a different layout or feature set.

## Features

| Feature | What you can do |
| --- | --- |
| **Personalized Home** | Browse the recommendations YouTube Music supplies to your session. Filter Home by songs, albums, playlists, or artists. The app refreshes the catalog on launch and updates the native shelves as YouTube Music renders them. |
| **Search and discovery** | Search the YouTube Music catalog, browse Explore and New Releases, and open albums, playlists, or artist pages. |
| **Library and liked music** | Open your saved library and liked songs using your YouTube Music account session. |
| **Native playback controls** | Play, pause, skip backward or forward, seek, mute, and adjust volume. The transport bar shows the current track and position. |
| **Floating mini player** | Keep track controls, a seek slider, and an orbital visualizer in a compact window. Pin it above other windows or jump back to the main player. |
| **Background playback** | Close the player windows and keep listening. Use the UYT Music menu bar item to reopen the main or mini player, or control playback. |
| **Music visualizer** | Enjoy a colorful transport bar and an expanded visualizer. **Playback Sync** follows track position and requires no capture permission. **Audio Response** optionally uses macOS capture permission to measure the app’s own audio. Both modes run without a microphone or camera. |
| **Audio quality** | Open YouTube Music’s playback settings from **Audio Quality**. Available quality options depend on the account and service. |
| **Google sign-in and passkey help** | Sign in with the options Google offers in the app. **Account Help** can open YouTube Music in Safari for passkeys. Safari and the embedded player use separate sessions. |
| **Optional ad filtering** | The **Block ads** setting filters selected requests and promotions and attempts to mute or skip detected in-stream ads. Some ads may still appear. Changing the setting reloads the service. |

## Install on a Mac

- **System requirement:** macOS 14 or later.
- **Download:** The [GitHub Releases page](../../releases) lists available binaries. The v1.5.0 Apple Silicon ZIP uses an ad-hoc signature and predates some features shown above.
- **Current code:** Build from source to try the latest version. The script targets the architecture of the Mac running the build.
- **Release verification:** See the [Apple Developer ID release process](RELEASING.md) for signed and notarized distribution.

## Listening workflow

1. Open **Home** for recommendations or press **⌘L** to search. Use **Explore** for new releases, or **Library** and **Liked music** for saved content.
2. Play a song and use the transport bar for playback and audio quality. Open **YouTube Music Account and Queue** for the service’s account and queue controls.
3. Open the expanded visualizer with **⇧⌘V**, or press **⇧⌘M** for the mini player and pin it above another app.
4. Close the windows to keep listening. Use the menu bar to restore a player window, or press **⌘Q** to quit.

| Shortcut | Action |
| --- | --- |
| ⌘L | Focus search |
| ⇧⌘P | Play or pause |
| ⇧⌘← / ⇧⌘→ | Previous or next track |
| ⇧⌘V | Toggle expanded visualizer |
| ⇧⌘M | Open Mini Player |
| ⌘Q | Quit UYT Music |

## Build from source

Use Xcode Command Line Tools with the macOS 26 SDK or newer. The app uses SwiftUI, AppKit, and system WebKit with zero third-party package dependencies and no app API key.

```sh
git clone https://github.com/iamsubha26/uyt-music.git
cd uyt-music
./scripts/build-app.sh
open 'dist/UYT Music.app'
```

The build script bundles the app icon and applies an ad-hoc signature for local builds. To run the project checks:

```sh
./scripts/check-release.sh
node scripts/test-catalog.mjs
codesign --verify --deep --strict 'dist/UYT Music.app'
```

Node.js is used by the catalog checks. Streaming, recommendations, and sign-in require access to YouTube Music.

## Architecture and release workflow

SwiftUI renders the catalog, playback interface, mini player, and visualizers. A system WebKit session handles YouTube Music streaming and the account session. The app updates its catalog from the active service pages and retains the last browse page when playback moves to a watch route.

| Workflow | Trigger | What it checks |
| --- | --- | --- |
| [macOS build and security checks](.github/workflows/security.yml) | Pull requests and pushes to `main` | Runs release and catalog checks, builds the development app, and verifies its signature. |
| [Apple Developer ID release](.github/workflows/apple-release.yml) | Matching version tag | Builds for Apple Silicon, signs with Developer ID and Hardened Runtime, submits to Apple for notarization, staples the ticket, verifies with Gatekeeper, and publishes the ZIP and SHA-256 checksum. |

See [RELEASING.md](RELEASING.md) for signing prerequisites, release environment configuration, and the publication gates.

## Support

[Open a GitHub issue](../../issues/new) with your macOS version, Mac architecture, app version, and steps to reproduce the behavior.

UYT Music is an independent project and is unaffiliated with YouTube or Google. Catalog content, recommendations, and account features are provided by YouTube Music.
