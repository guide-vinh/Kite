import Foundation

/// The order the open projects were last activated in, most recent first, for this app run only (nothing is
/// persisted; project switcher spec §3). Pure.
struct ProjectActivationOrder: Sendable, Equatable {
    private(set) var recentFirst: [URL] = []

    /// `url`'s window became key: it moves to the front.
    mutating func activate(_ url: URL) {
        guard recentFirst.first != url else {
            return
        }
        recentFirst.removeAll { $0 == url }
        recentFirst.insert(url, at: 0)
    }

    /// `url`'s project closed: it drops out, so a reopened project starts over.
    mutating func remove(_ url: URL) {
        recentFirst.removeAll { $0 == url }
    }

    /// `railOrder` with the activated projects first, most recent first, then the others in rail order.
    func ordered(_ railOrder: [URL]) -> [URL] {
        let activated = recentFirst.filter(railOrder.contains)
        return activated + railOrder.filter { !recentFirst.contains($0) }
    }
}
