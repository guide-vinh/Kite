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
