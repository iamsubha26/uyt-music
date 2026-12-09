import SwiftUI

struct SpringButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.86 : 1)
            .opacity(isEnabled ? (configuration.isPressed ? 0.76 : 1) : 0.42)
            .animation(reduceMotion ? nil : pressAnimation(configuration.isPressed),
                       value: configuration.isPressed)
    }

    private func pressAnimation(_ pressed: Bool) -> Animation {
        pressed ? .easeOut(duration: 0.09) : .spring(response: 0.32, dampingFraction: 0.44)
    }
}

struct ExpandedVisualizer: View {
    let playback: Playback
    let audioMeter: AudioWaveMeter
    let enableAudioResponse: () -> Void
    let usePlaybackSync: () -> Void
    let syncing: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            TransportVisualizer(
                playback: playback, audioMeter: syncing ? audioMeter : nil, expanded: true
            )
            VStack(alignment: .leading, spacing: 5) {
                Text(playback.title.isEmpty ? "Nothing playing" : playback.title)
                    .font(.largeTitle.weight(.semibold))
                    .lineLimit(2)
                if !playback.artist.isEmpty {
                    Text(playback.artist)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Menu {
                    Button("Playback Sync", action: usePlaybackSync)
                    Button(audioMeter.state == .unavailable ? "Retry Audio Response" : "Audio Response (Requires Permission)",
                           action: enableAudioResponse)
                } label: {
                    Label(syncing && audioMeter.state == .listening ? "Audio Response" : "Playback Sync",
                          systemImage: "waveform")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .padding(.top, 8)
                Text(modeDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(34)
        }
        .clipped()
    }

    private var modeDescription: String {
        guard syncing else { return "Follows the song’s position. No permissions needed." }
        switch audioMeter.state {
        case .idle: return "Play a song to start optional audio analysis."
        case .connecting: return "Waiting for audio access. Playback Sync is active."
        case .listening: return "Responds to UYT Music’s sound when audio samples are available."
        case .unavailable: return "Audio access is unavailable. Playback Sync is active."
        }
    }
}
