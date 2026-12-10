import Foundation

struct CatalogRefresh {
    private var revision: Int?
    private var nextScan: TimeInterval = 0
    private var lastScan: TimeInterval?
    private var emptySince: TimeInterval?

    mutating func invalidate() { self = CatalogRefresh() }

    mutating func shouldScan(revision: Int?, now: TimeInterval) -> Bool {
        guard now >= nextScan else { return false }
        let recoveringEmptyFeed = emptySince != nil
        let changed = revision != self.revision
        let fallbackDue = lastScan.map { now - $0 >= 15 } ?? true
        guard recoveringEmptyFeed || changed || fallbackDue else { return false }
        self.revision = revision
        lastScan = now
        nextScan = now + 0.65
        return true
    }

    mutating func shouldPublish(isEmpty: Bool, now: TimeInterval) -> Bool {
        guard isEmpty else {
            emptySince = nil
            return true
        }
        if emptySince == nil { emptySince = now }
        guard let emptySince, now - emptySince >= 2 else { return false }
        self.emptySince = nil
        return true
    }

    mutating func retrySoon() {
        lastScan = nil
    }
}
