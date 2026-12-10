import AppKit
import SwiftUI

struct MiniPlayer: View {
    let session: MusicSession
    @Environment(\.openWindow) private var openWindow
    @AppStorage("miniPlayerFloats") private var floats = true

    private var track: Playback { session.playback }

    var body: some View {
        ZStack {
            MiniPlayerVisualizer(playback: track)
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Spacer()
                    Button {
                        floats.toggle()
                    } label: {
                        Label(floats ? "Unpin Mini Player" : "Keep Mini Player on Top",
                              systemImage: floats ? "pin.fill" : "pin")
                            .foregroundStyle(floats ? uytAccent : .white)
                            .frame(width: 30, height: 30)
                    }
                    .help(floats ? "Unpin Mini Player" : "Keep Mini Player on Top")
                    Button {
                        openWindow(id: "main")
                    } label: {
                        Label("Open Main Player", systemImage: "arrow.up.left.and.arrow.down.right")
                            .frame(width: 30, height: 30)
                    }
                    .help("Open Main Player")
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                Spacer(minLength: 98)
                footer
            }
        }
        .frame(minWidth: 390, idealWidth: 448, maxWidth: 540,
               minHeight: 286, idealHeight: 310, maxHeight: 405)
        .background(MiniWindowPlacement(floating: floats).allowsHitTesting(false))
        .preferredColorScheme(.dark)
        .tint(uytAccent)
        .buttonStyle(SpringButtonStyle())
        .labelStyle(.iconOnly)
        .task { session.startMonitoring() }
    }

    private var footer: some View {
        VStack(spacing: 9) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title.isEmpty ? "Nothing playing" : track.title)
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(track.title)
                    Text(track.artist.isEmpty ? "UYT Music" : track.artist)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.68))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 7) {
                    Button {
                        session.skip(forward: false)
                    } label: {
                        Label("Previous Track", systemImage: "backward.end.fill")
                            .frame(width: 30, height: 34)
                    }
                    .disabled(!track.canGoBack)
                    Button(action: session.togglePlay) {
                        Label(track.playing ? "Pause" : "Play", systemImage: track.playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 42, height: 42)
                            .modifier(TransportGlass(shape: Circle(), tint: .indigo.opacity(0.65), interactive: true))
                    }
                    .disabled(track.title.isEmpty && track.duration <= 0)
                    Button {
                        session.skip(forward: true)
                    } label: {
                        Label("Next Track", systemImage: "forward.end.fill")
                            .frame(width: 30, height: 34)
                    }
                    .disabled(!track.canGoForward)
                }
                .font(.system(size: 13, weight: .semibold))
            }
            MiniPlayerProgress(playback: track, seek: session.seek)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 11)
        .background {
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 0.055, green: 0.07, blue: 0.115).opacity(0.95))
                .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.15)) }
        }
        .padding(12)
    }
}

private struct MiniPlayerProgress: View {
    let playback: Playback
    let seek: (Double) -> Void
    @ViewState private var preview: Double?
    @ViewState private var scrubbing = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !playback.clock.isAdvancing || scrubbing)) { _ in
            let position = preview ?? playback.clock.position(at: ProcessInfo.processInfo.systemUptime)
            HStack(spacing: 8) {
                Text(timestamp(position))
                    .frame(minWidth: 34, alignment: .leading)
                    .accessibilityHidden(true)
                Slider(value: Binding(
                    get: { min(position, max(playback.duration, 1)) },
                    set: { value in
                        if scrubbing { preview = value }
                        else { seek(value) }
                    }
                ), in: 0...max(playback.duration, 1), onEditingChanged: { editing in
                    scrubbing = editing
                    if !editing, let preview {
                        seek(preview)
                        self.preview = nil
                    }
                }) {
                    Text("Playback position")
                }
                .labelsHidden()
                .controlSize(.small)
                .disabled(playback.duration <= 0)
                Text(timestamp(playback.duration))
                    .frame(minWidth: 34, alignment: .trailing)
                    .accessibilityHidden(true)
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(Color.white.opacity(0.70))
        }
    }

    private func timestamp(_ seconds: Double) -> String {
        Duration.seconds(min(max(seconds, 0), 360_000)).formatted(.time(pattern: .minuteSecond))
    }
}

private struct MiniWindowPlacement: NSViewRepresentable {
    let floating: Bool

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { [weak view] in
            view?.window?.level = floating ? .floating : .normal
        }
    }
}
