import CoreGraphics

/// Holds back the pills' width changes (step 50 W5, FR-TERM-82): a pill's natural width (title, marks) may change
/// every few hundred milliseconds while a program runs (Claude Code sets its task as the title), and a strip that
/// re-flowed on each change would jitter. A new pill takes its width at once; after that a changed width is applied
/// at once when the pill has not changed for `interval`, otherwise it waits and the last value is applied when the
/// interval ends, so each pill changes at most once per interval. The strip applies them without animation. Pure:
/// the caller passes the time.
///
/// A change of the pill's state mark (a program such as Claude Code starts or ends: the dot becomes the sparkle) is a
/// one-off, not title churn: its width is applied at once and starts no interval, so the title the program sets right
/// after it is not held back with a cut "✳…" for an interval (live0110 LF.chat).
struct TerminalPillWidthThrottle<ID: Hashable & Sendable>: Equatable, Sendable {
    let interval: Duration
    /// The widths the strip lays out.
    private(set) var applied: [ID: CGFloat] = [:]
    /// When each pill last changed width (none yet for a pill that kept its first width).
    private var changedAt: [ID: ContinuousClock.Instant] = [:]
    /// The latest width of a pill whose change waits for its interval to end.
    private var pending: [ID: CGFloat] = [:]
    /// Each pill's state mark at the last update (`marks` given).
    private var marks: [ID: TerminalPillMark] = [:]

    init(interval: Duration = Timing.terminalPillWidthInterval) {
        self.interval = interval
    }

    /// The pills' current natural widths (and state marks): new pills take theirs at once, closed ones are forgotten,
    /// a pill whose mark changed takes its width at once without starting an interval, another changed width is
    /// applied or held as described above.
    mutating func update(
        _ targets: [ID: CGFloat], marks newMarks: [ID: TerminalPillMark] = [:], now: ContinuousClock.Instant
    ) {
        applied = applied.filter { targets[$0.key] != nil }
        changedAt = changedAt.filter { targets[$0.key] != nil }
        pending = pending.filter { targets[$0.key] != nil }
        let markChanged = Set(newMarks.keys.filter { id in marks[id].map { $0 != newMarks[id] } ?? false })
        marks = newMarks
        for (id, width) in targets {
            guard let current = applied[id], !markChanged.contains(id) else {
                applied[id] = width
                pending[id] = nil
                changedAt[id] = nil // No interval: the next title change is applied at once.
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
