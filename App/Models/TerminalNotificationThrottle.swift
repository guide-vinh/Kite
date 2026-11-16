import Foundation

/// The per-tab rate limit of background notifications (brief 50-peer-5 item 3). Pure, no timers: the caller passes the
/// time and runs the flush it is told to schedule.
///
/// The first item of a tab posts at once. An item inside `interval` of the tab's last post is held instead (a later
/// one replaces it: folded); the first held item of a window says when to flush, and `takeDue` then hands the held one
/// over to post. So a stream of triggers posts at most once per interval, and the last trigger is never lost.
struct TerminalNotificationThrottle<Item: Sendable & Equatable>: Sendable, Equatable {
    enum Decision: Sendable, Equatable {
        case postNow
        /// Held; `flushAfter` is set only for the first held item of the window (schedule one flush).
        case folded(flushAfter: Duration?)
    }

    let interval: Duration
    private var lastPost: [UUID: ContinuousClock.Instant] = [:]
    private var pending: [UUID: Item] = [:]

    init(interval: Duration = Timing.terminalNotificationInterval) {
        self.interval = interval
    }

    mutating func offer(_ item: Item, for tab: UUID, now: ContinuousClock.Instant) -> Decision {
        guard let last = lastPost[tab], last.duration(to: now) < interval else {
            pending[tab] = nil
            lastPost[tab] = now
            return .postNow
        }
        let isFirstHeld = pending[tab] == nil
        pending[tab] = item
        return .folded(flushAfter: isFirstHeld ? interval - last.duration(to: now) : nil)
    }

    /// The held item, once its window has ended (it counts as posted now); `nil` when none is held or it is early.
    mutating func takeDue(for tab: UUID, now: ContinuousClock.Instant) -> Item? {
        guard let item = pending[tab], let last = lastPost[tab], last.duration(to: now) >= interval else {
            return nil
        }
        pending[tab] = nil
        lastPost[tab] = now
        return item
    }

    func hasPending(for tab: UUID) -> Bool {
        pending[tab] != nil
    }

    /// The tab was seen: a held item is no longer news. The rate limit stays.
    mutating func dropPending(for tab: UUID) {
        pending[tab] = nil
    }

    /// The tab closed.
    mutating func forget(_ tab: UUID) {
        pending[tab] = nil
        lastPost[tab] = nil
    }
}
