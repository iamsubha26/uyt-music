import SwiftUI

struct MiniPlayerVisualizer: View {
    let playback: Playback
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let ink = Color(red: 0.035, green: 0.035, blue: 0.092)
    private let violet = Color(red: 0.57, green: 0.42, blue: 1)
    private let mint = Color(red: 0.38, green: 0.94, blue: 0.87)
    private let rose = Color(red: 1, green: 0.44, blue: 0.64)

    var body: some View {
        let moving = playback.animatesVisualizer && !reduceMotion
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !moving)) { _ in
            let phase = reduceMotion ? 0.0
                : playback.clock.position(at: moving ? ProcessInfo.processInfo.systemUptime : playback.clock.sampledAt)
            Canvas { context, size in
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.38)
                let radius = min(size.width * 0.35, size.height * 0.52)
                let horizon = CGRect(origin: .zero, size: size)
                context.fill(Path(horizon), with: .radialGradient(
                    Gradient(colors: [Color(red: 0.145, green: 0.098, blue: 0.275), ink]),
                    center: center, startRadius: 5, endRadius: radius * 1.75
                ))

                let disk = CGRect(x: center.x - radius * 0.43, y: center.y - radius * 0.43,
                                  width: radius * 0.86, height: radius * 0.86)
                context.fill(Path(ellipseIn: disk), with: .radialGradient(
                    Gradient(colors: [violet.opacity(0.01), violet.opacity(0.30), rose.opacity(0.36)]),
                    center: CGPoint(x: center.x + radius * 0.10, y: center.y - radius * 0.13),
                    startRadius: radius * 0.14, endRadius: radius * 0.56
                ))
                context.stroke(Path(ellipseIn: disk), with: .color(violet.opacity(0.45)), lineWidth: 0.75)

                let gradient = GraphicsContext.Shading.linearGradient(
                    Gradient(colors: [rose.opacity(0.72), violet, mint, violet, rose.opacity(0.82)]),
                    startPoint: CGPoint(x: center.x - radius, y: center.y + radius / 2),
                    endPoint: CGPoint(x: center.x + radius, y: center.y - radius / 2)
                )
                for layer in 0..<5 {
                    let orbit = ribbon(center: center, radius: radius, phase: phase, layer: layer)
                    let alpha = 0.98 - Double(layer) * 0.15
                    if layer < 2 {
                        context.drawLayer { glow in
                            glow.addFilter(.blur(radius: 6))
                            glow.opacity = alpha * 0.95
                            glow.stroke(orbit, with: gradient, lineWidth: 4.2)
                        }
                    }
                    context.drawLayer { line in
                        line.opacity = alpha
                        line.stroke(orbit, with: gradient, lineWidth: layer == 0 ? 1.65 : 0.86)
                    }
                }

                let gleam = ribbonPoint(phase * 0.8 + 0.65, center: center, radius: radius, phase: phase, layer: 0)
                let spark = Path(ellipseIn: CGRect(x: gleam.x - 2, y: gleam.y - 2, width: 4, height: 4))
                context.fill(spark, with: .color(mint))
            }
        }
        .overlay(alignment: .top) {
            LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 54)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func ribbon(center: CGPoint, radius: Double, phase: Double, layer: Int) -> Path {
        Path { curve in
            for index in 0...140 {
                let theta = Double(index) / 140 * 2 * .pi
                let point = ribbonPoint(theta, center: center, radius: radius, phase: phase, layer: layer)
                if index == 0 { curve.move(to: point) }
                else { curve.addLine(to: point) }
            }
            curve.closeSubpath()
        }
    }

    private func ribbonPoint(_ theta: Double, center: CGPoint, radius: Double,
                             phase: Double, layer: Int) -> CGPoint {
        let index = Double(layer)
        let radiusScale = 1 - 0.071 * index
        let tilt = -0.26 + 0.13 * index
        let echo = 0.046 * sin(theta * 5 - phase * 1.3 + index * 0.42)
        let horizontal = radius * (radiusScale + echo) * cos(theta)
        let vertical = radius * ((0.28 + index * 0.055) * sin(theta)
                                 + 0.12 * sin(theta * 2 + phase * 0.72 + index * 0.39))
        return CGPoint(x: center.x + horizontal * cos(tilt) - vertical * sin(tilt),
                       y: center.y + horizontal * sin(tilt) + vertical * cos(tilt))
    }
}
