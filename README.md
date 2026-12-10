# UYT Music

UYT Music is an unofficial macOS desktop player for YouTube Music. The native SwiftUI catalog and playback controls use the system WebKit player for streaming and the YouTube Music account session. The app requires macOS 14 or later and uses no third-party packages or API keys.

## Download and build

Get the Apple Silicon build from [GitHub Releases](../../releases/latest), or build a copy for your Mac with Xcode Command Line Tools and the macOS 26 SDK or newer:

```sh
./scripts/build-app.sh
open 'dist/UYT Music.app'
```

The v1.5.0 download uses an ad-hoc signature. Future release builds follow the [Apple Developer ID release process](RELEASING.md).

## Playback and settings

- Browse personal recommendations in **Home**, use its filters for songs, albums, playlists, and artists, or open **New Releases** from Albums or **Explore**. Press **Command-L** to search. The app loads Home from YouTube Music at launch and updates native shelves as the service renders them. During the watch route, the catalog keeps the last browse page available without reloading playback. Press **Command-Shift-P** to toggle playback.
- Click the waveform or press **Command-Shift-V** to open the full-window visualizer. By default, **Playback Sync** follows the song position without asking for permissions. **Audio Response** is optional and measures the app’s sound after you grant macOS capture permission. Neither mode uses the microphone or camera.
- Open the floating **Mini Player** with **Command-Shift-M**, the toolbar, or the UYT Music menu bar icon. Closing the windows keeps playback running. Quit from the menu bar or press **Command-Q** to stop the app.
- Use **Audio Quality** to open YouTube Music’s playback settings. Available settings depend on your account.
- The in-app Google sign-in page supports the options offered by Google. **Account Help** can open YouTube Music in Safari for passkeys. Safari and the embedded player maintain separate sessions.
- **Block ads** filters selected ad requests and promotions and attempts to mute or skip detected in-stream ads. Some ads can still appear. Changing this setting reloads the service.
