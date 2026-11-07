import Foundation

/// Where a time-driven view takes its motion from (the commit spinner, the branch progress bar): the wall clock in the
/// app, or a fixed phase, so a render shows the same frame every time.
enum MotionClock: Equatable, Sendable {
    /// The wall clock: the view moves.
    case live
    /// A fixed point of the view's cycle, as a share of it (0 ..< 1): the view stands still there.
    case pinned(phase: Double)

    var isLive: Bool {
        self == .live
    }

    /// The fixed phase; `nil` on the wall clock.
    var pinnedPhase: Double? {
        if case let .pinned(phase) = self {
            phase
        } else {
            nil
        }
    }

    /// The share (0 ..< 1) of a cycle of `period` seconds reached at `date`; a pinned clock ignores the date.
    func phase(at date: Date, period: TimeInterval) -> Double {
        switch self {
        case .live:
            (date.timeIntervalSinceReferenceDate / period).truncatingRemainder(dividingBy: 1)
        case let .pinned(phase):
            phase
        }
    }
}
