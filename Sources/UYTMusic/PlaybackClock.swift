import Foundation

struct PlaybackClock: Equatable {
    var position = 0.0
    var duration = 0.0
    var rate = 0.0
    var sampledAt = 0.0

    var isAdvancing: Bool { rate > 0 }

    func position(at uptime: TimeInterval) -> TimeInterval {
        // Stop extrapolating if WebKit stops returning playback updates.
        let elapsed = min(max(uptime - sampledAt, 0), 1.25)
        let estimate = position + elapsed * rate
        return duration > 0 ? min(estimate, duration) : estimate
    }
}
