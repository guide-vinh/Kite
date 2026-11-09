/// One terminal tab's visual bell: its flash count and its "bell rang" mark (Q10; TE-SEC-06 rate limit).
///
/// Pure, no timers: the caller passes the time and how visible the tab is. No flash is ever queued: a bell inside
/// `minimumInterval` of the last flash does nothing, so a stream of bells flashes at most once per interval and
/// nothing is left over when it stops. Bells that are not shown (Reduce Motion or a hidden strip) use no slot.
/// One state per tab, so a noisy tab never silences another.
public struct TerminalBellState: Sendable, Equatable {
    public let minimumInterval: Duration
    /// The tab rang while it was not in view, or in view with Reduce Motion, and has not been viewed since.
    public private(set) var isMarked = false
    /// Grows by one per flash; the tab's view flashes when it changes.
    public private(set) var flashGeneration = 0
    private var lastFlash: ContinuousClock.Instant?

    public init() {
        self.init(minimumInterval: TerminalKitTiming.bellMinimumInterval)
    }

    init(minimumInterval: Duration) {
        self.minimumInterval = minimumInterval
    }

    /// Records one bell. A tab in view gets no mark; with Reduce Motion it gets the mark instead of a flash. A tab that
    /// is not in view always gets the mark, and flashes too while the strip is on screen.
    public mutating func ring(visibility: TerminalBellVisibility, reduceMotion: Bool, now: ContinuousClock.Instant) {
        if visibility != .inView || reduceMotion {
            isMarked = true
        }
        guard visibility != .hidden, !reduceMotion, mayFlash(at: now) else {
            return
        }
        flashGeneration += 1
        lastFlash = now
    }

    /// The tab came into view, or the user typed in it.
    public mutating func clearMark() {
        isMarked = false
    }

    private func mayFlash(at now: ContinuousClock.Instant) -> Bool {
        guard let lastFlash else {
            return true
        }
        return lastFlash.duration(to: now) >= minimumInterval
    }
}
