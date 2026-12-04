import Foundation

/// Durations of the DRAGTABS check (`DT.move`).
public extension Timing {
    /// How long the person at the Mac must have been idle before a drag moves the real pointer (PO rule: 20 s).
    static let pointerDragMinimumIdle: Duration = .seconds(20)
    /// The pause after mouse-down before the pointer moves, and before mouse-up, so AppKit starts and ends the drag
    /// session as it does for a hand.
    static let pointerDragHold: Duration = .milliseconds(300)
    /// The gap between two moves of a pointer drag.
    static let pointerDragEventGap: Duration = .milliseconds(20)
}

/// Durations of the real-pointer pass (`DT.pointer`, run by `docs/slp/handoff/work/dtmove/run.sh` in an idle window
/// the PO grants).
public extension Timing {
    /// The idle the person must have left before each drag of `DT.pointer` (the PO's granted window: 2 s).
    static let dtPointerMinimumIdle: Duration = .seconds(2)
    /// The pause after each drag: the drop settles and, as the check's own posted events may count as input, the
    /// idle the next drag needs passes.
    static let dtPointerSettle: Duration = .milliseconds(2500)
}
