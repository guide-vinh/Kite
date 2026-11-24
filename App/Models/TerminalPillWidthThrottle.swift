import CoreGraphics

/// Holds back the pills' width changes (step 50 W5, FR-TERM-82): a pill's natural width (title, marks) may change
/// every few hundred milliseconds while a program runs (Claude Code sets its task as the title), and a strip that
/// re-flowed on each change would jitter. A new pill takes its width at once; after that a changed width is applied
/// at once when the pill has not changed for `interval`, otherwise it waits and the last value is applied when the
/// interval ends, so each pill changes at most once per interval. The strip applies them without animation. Pure:
/// the caller passes the time.
struct TerminalPillWidthThrottle<ID: Hashable & Sendable>: Equatable, Sendable {
    let interval: Duration
    /// The widths the strip lays out.
    private(set) var applied: [ID: CGFloat] = [:]
    /// When each pill last changed width (none yet for a pill that kept its first width).
    private var changedAt: [ID: ContinuousClock.Instant] = [:]
    /// The latest width of a pill whose change waits for its interval to end.
    private var pending: [ID: CGFloat] = [:]

    init(interval: Duration = Timing.terminalPillWidthInterval) {
        self.interval = interval
    }

    /// The pills' current natural widths: new pills take theirs at once, closed ones are forgotten, a changed width is
    /// applied or held as described above.
    mutating func update(_ targets: [ID: CGFloat], now: ContinuousClock.Instant) {
        applied = applied.filter { targets[$0.key] != nil }
        changedAt = changedAt.filter { targets[$0.key] != nil }
        pending = pending.filter { targets[$0.key] != nil }
        for (id, width) in targets {
            guard let current = applied[id] else {
                applied[id] = width
                continue
            }
            if width == current {
                pending[id] = nil
            } else if let last = changedAt[id], now < last + interval {
                pending[id] = width
            } else {
                apply(width, to: id, now: now)
            }
        }
    }

    /// Applies every held width whose interval has ended by `now`.
    mutating func flush(now: ContinuousClock.Instant) {
        for (id, width) in pending where (changedAt[id].map { $0 + interval <= now } ?? true) {
            apply(width, to: id, now: now)
        }
    }

    /// When the next held width is due; `nil` while nothing waits.
    var nextDeadline: ContinuousClock.Instant? {
        pending.keys.compactMap { changedAt[$0].map { $0 + interval } }.min()
    }

    private mutating func apply(_ width: CGFloat, to id: ID, now: ContinuousClock.Instant) {
        applied[id] = width
        changedAt[id] = now
        pending[id] = nil
    }
}
