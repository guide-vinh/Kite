import SwiftUI

/// Tab drags' animations (DRAGTABS): short slides, none at all with Reduce Motion (pure, tested).
extension Motion {
    /// The insertion line moving to another slot; `nil` (it jumps) with Reduce Motion.
    static func tabDropLine(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.tabDropLineMove)
    }

    /// The chips taking their new order after a drop; `nil` (they jump) with Reduce Motion.
    static func tabDrop(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.tabDropReorder)
    }
}
