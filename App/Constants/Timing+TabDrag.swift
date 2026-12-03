import Foundation

/// Tab drags between and within the strips (DRAGTABS).
extension Timing {
    /// The insertion line sliding to the next slot under the pointer (none with Reduce Motion).
    static let tabDropLineMove: TimeInterval = 0.08
    /// Chips sliding into their new order after a drop, as the rail's tiles do (none with Reduce Motion).
    static let tabDropReorder: TimeInterval = 0.18
}
