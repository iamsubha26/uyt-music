import SwiftUI

struct TransportBar: View {
    let session: MusicSession
    let showingVisualizer: Bool
    let toggleVisualizer: () -> Void
    let audioMeter: AudioWaveMeter
    let syncing: Bool
    @ViewState private var seekPreview: Double?
    @ViewState private var seeking = false
    @ViewState private var qualityHelp = false
    @ViewState private var qualityResult: MusicSession.AudioQualitySettingsResult?

    private var track: Playback { session.playback }
    private var loaded: Bool { track.duration > 0 || track.playing || !track.title.isEmpty }

    var body: some View {
        HStack(spacing: 23) {
            HStack(spacing: 11) {
                Button(action: toggleVisualizer) {
                    Label(showingVisualizer ? "Show Catalog" : "Expand Visualizer",
                          systemImage: showingVisualizer ? "square.grid.2x2" : "waveform")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .modifier(TransportGlass(shape: RoundedRectangle(cornerRadius: 13),
                                                tint: .indigo.opacity(0.32), interactive: true))
                }
                .accessibilityLabel(showingVisualizer ? "Show Catalog" : "Expand Visualizer")
                .help(showingVisualizer ? "Show catalog" : "Expand visualizer")
                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title.isEmpty ? "Nothing playing" : track.title)
                        .font(.headline).lineLimit(1)
                    Text(track.artist.isEmpty ? "YouTube Music" : track.artist)
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(width: 216, alignment: .leading)

            VStack(spacing: 4) {
                HStack(spacing: 8) {
                    Button {
                        session.skip(forward: false)
                    } label: {
                        transportGlyph("Previous Track", symbol: "backward.end.fill")
                    }
                    .disabled(!track.canGoBack)
                    Button(action: session.togglePlay) {
                        Label(track.playing ? "Pause" : "Play", systemImage: track.playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .modifier(TransportGlass(shape: Circle(),
                                                    tint: .teal.opacity(0.58), interactive: true))
                    }
                    .disabled(!loaded)
                    Button {
                        session.skip(forward: true)
                    } label: {
                        transportGlyph("Next Track", symbol: "forward.end.fill")
                    }
                    .disabled(!track.canGoForward)
                }
                HStack(spacing: 8) {
                    Text(clock(seekPreview ?? track.position)).frame(width: 43, alignment: .trailing)
                    Slider(value: Binding(
                        get: { min(seekPreview ?? track.position, max(track.duration, 1)) },
                        set: {
                            if seeking { seekPreview = $0 }
                            else { session.seek($0) }
                        }
                    ), in: 0...max(track.duration, 1), onEditingChanged: { editing in
                        seeking = editing
                        if !editing, let seekPreview {
                            session.seek(seekPreview)
                            self.seekPreview = nil
                        }
                    }) { Text("Playback position") }
                        .labelsHidden()
                        .disabled(track.duration <= 0)
                    Text(clock(track.duration)).frame(width: 43, alignment: .leading)
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.white.opacity(0.82))
                .padding(.horizontal, 7)
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 8) {
                Button(track.muted ? "Unmute" : "Mute",
                       systemImage: track.muted ? "speaker.slash" : "speaker.wave.2",
                       action: session.toggleMute)
                Slider(value: Binding(
                    get: { track.muted ? 0 : track.volume },
                    set: session.setVolume
                )) { Text("Volume") }
                    .labelsHidden()
            }
            .frame(width: 108)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .modifier(TransportGlass(shape: Capsule()))
            .disabled(!loaded)

            Button {
                qualityResult = nil
                qualityHelp.toggle()
            } label: {
                Label("Audio Quality", systemImage: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 37, height: 37)
                    .modifier(TransportGlass(shape: Circle(),
                                            tint: .purple.opacity(0.28), interactive: true))
            }
            .help("Audio quality")
            .popover(isPresented: $qualityHelp, arrowEdge: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Audio Quality").font(.headline)
                    Text(qualityMessage)
                        .foregroundStyle(.secondary)
                    Button {
                        Task {
                            let result = await session.openAudioQualitySettings()
                            if result == .opened { qualityHelp = false }
                            else { qualityResult = result }
                        }
                    } label: {
                        Text("Open Playback Settings")
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(uytAccent.opacity(0.16), in: .rect(cornerRadius: 7))
                    }
                    .foregroundStyle(uytAccent)
                }
                .padding(15)
                .frame(width: 258, alignment: .leading)
            }
        }
        .labelStyle(.iconOnly)
        .controlSize(.small)
        .padding(.horizontal, 20)
        .frame(height: 88)
        .background {
            TransportVisualizer(playing: syncing && track.playing && !track.muted && track.volume > 0,
                                meter: audioMeter)
        }
    }

    private func transportGlyph(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .modifier(TransportGlass(shape: Circle(), interactive: true))
    }

    private var qualityMessage: String {
        switch qualityResult {
        case .signInRequired:
            "Sign in to YouTube Music to see the Playback settings available for your account."
        case .unavailable:
            "Open the profile menu in YouTube Music and choose Settings → Playback."
        default:
            "Choose Audio quality in YouTube Music’s Playback settings. Options depend on your account."
        }
    }

    private func clock(_ value: Double) -> String {
        let seconds = Int(min(max(0, value.isFinite ? value : 0), 359_999))
        return seconds >= 3600
            ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
            : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
