import Foundation

/// What the screen did with one escape sequence, for its counters.
enum SequenceOutcome: Sendable, Equatable {
    /// Implemented and applied (or answered).
    case handled
    /// Recognised, deliberately without effect (TE-SEQ-38 and brief T7): counts in `ignoredSequenceCount`.
    case ignored
    /// Not recognised at all: counts in `unhandledSequenceCount`.
    case unhandled

    init(handled: Bool) {
        self = handled ? .handled : .unhandled
    }
}
