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
    let sync: () -> Void
    let syncing: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            TransportVisualizer(
                playing: syncing && playback.playing && !playback.muted && playback.volume > 0,
                meter: audioMeter, expanded: true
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
                if !syncing || audioMeter.state == .unavailable {
                    Button(syncing ? "Retry Audio Sync" : "Enable Audio Sync", action: sync)
                        .font(.callout.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .modifier(TransportGlass(shape: Capsule(), interactive: true))
                        .padding(.top, 8)
                }
                if audioMeter.state == .unavailable {
                    Text("Allow UYT Music in System Settings → Privacy & Security → Screen & System Audio Recording.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(34)
        }
        .clipped()
    }
}
