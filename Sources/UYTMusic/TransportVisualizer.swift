import SwiftUI

struct TransportVisualizer: View {
    let playback: Playback
    let audioMeter: AudioWaveMeter?
    var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let night = Color(red: 0.047, green: 0.062, blue: 0.105)
    private let violet = Color(red: 0.49, green: 0.31, blue: 0.94)
    private let turquoise = Color(red: 0.16, green: 0.82, blue: 0.79)
    private let coral = Color(red: 0.96, green: 0.35, blue: 0.52)

    var body: some View {
        let animating = playback.animatesVisualizer && !reduceMotion
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !animating)) { _ in
            let measuredLevels = animating ? audioMeter?.freshLevels : nil
            let levels = measuredLevels ?? AudioBands()
            let progress = reduceMotion || measuredLevels != nil ? 0
                : playback.clock.position(at: animating ? ProcessInfo.processInfo.systemUptime : playback.clock.sampledAt)
            Canvas { context, size in
                let bounds = CGRect(origin: .zero, size: size)
                context.fill(Path(bounds), with: .linearGradient(
                    Gradient(colors: [night, Color(red: 0.10, green: 0.068, blue: 0.18), night]),
                    startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)
                ))

                let colors = Gradient(stops: [
                    .init(color: coral, location: 0),
                    .init(color: violet, location: 0.30),
                    .init(color: turquoise, location: 0.68),
                    .init(color: Color(red: 0.42, green: 0.57, blue: 0.97), location: 0.87),
                    .init(color: coral, location: 1)
                ])
                let spectrum = GraphicsContext.Shading.linearGradient(
                    colors, startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height * 0.25)
                )
                for layer in 0..<3 {
                    let crest = wave(in: size, levels: levels, progress: progress, layer: layer)
                    var bed = crest
                    bed.addLine(to: CGPoint(x: size.width, y: size.height))
                    bed.addLine(to: CGPoint(x: 0, y: size.height))
                    bed.closeSubpath()
                    context.drawLayer { ribbon in
                        ribbon.opacity = Double(3 - layer) * 0.102
                        ribbon.fill(bed, with: spectrum)
                    }
                    context.drawLayer { edge in
                        edge.opacity = Double(3 - layer) * 0.19
                        edge.stroke(crest, with: spectrum, lineWidth: layer == 0 ? 1.7 : 1)
                    }
                }
            }
        }
        .overlay {
            LinearGradient(colors: [.black.opacity(0.50), .clear, .black.opacity(0.15)],
                           startPoint: .top, endPoint: .bottom)
        }
        .overlay(alignment: .top) {
            Rectangle().fill(.white.opacity(expanded ? 0 : 0.13)).frame(height: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func wave(in size: CGSize, levels: AudioBands, progress: TimeInterval, layer: Int) -> Path {
        let offset = Double(layer)
        return Path { path in
            for sample in 0...88 {
                let x = Double(sample) / 88
                let phase = x * 2 * .pi
                let bass = levels.bass
                let mids = levels.mids
                let treble = levels.treble
                let primary = sin(phase * (1.5 + offset * 0.28) + offset + bass * 1.35 + progress * 1.25)
                let ripple = sin(phase * 4.1 + mids * 2.4 - offset * 0.7 - progress * 0.66)
                let shimmer = sin(phase * 8.4 + treble * 3.8 + offset + progress * 0.89)
                let amplitude = expanded ? 1.34 : 1.0
                let y = 0.39 + offset * 0.14
                    + amplitude * ( (0.09 + bass * 0.13) * primary
                    + (0.045 + mids * 0.07) * ripple + treble * 0.05 * shimmer )
                    - levels.strongest * 0.075
                let point = CGPoint(x: x * size.width, y: y * size.height)
                if sample == 0 { path.move(to: point) }
                else { path.addLine(to: point) }
            }
        }
    }
}

struct TransportGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    var tint: Color? = nil
    var interactive = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(tint?.opacity(0.7) ?? Color(red: 0.13, green: 0.15, blue: 0.20), in: shape)
                .overlay { shape.strokeBorder(.white.opacity(0.19)).allowsHitTesting(false) }
        } else if #available(macOS 26, *) {
            let glass = Glass.regular.tint(tint)
            content.glassEffect(interactive ? glass.interactive() : glass, in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape)
                .background(tint?.opacity(0.34) ?? .clear, in: shape)
                .overlay { shape.strokeBorder(.white.opacity(0.22)).allowsHitTesting(false) }
        }
    }
}
