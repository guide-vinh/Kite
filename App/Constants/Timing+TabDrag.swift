import Foundation

/// Tab drags between and within the strips (DRAGTABS).
extension Timing {
    /// The insertion line sliding to the next slot under the pointer (none with Reduce Motion).
    static let tabDropLineMove: TimeInterval = 0.08
    /// Chips sliding into their new order after a drop, as the rail's tiles do (none with Reduce Motion).
    static let tabDropReorder: TimeInterval = 0.18
    /// How often a tab drag checks whether the mouse button is up (`.onDrag` has no end callback), so a drag that
    /// ended outside the strips leaves no state behind.
    static let tabDragEndPoll: Duration = .milliseconds(100)
    /// How long the drag state outlives the mouse button: the drop arrives a moment after the button is up, and a state
    /// already ended then would lose it. The drag session's own end normally ends the state sooner.
    static let tabDragDropGrace: Duration = .seconds(1)
}
