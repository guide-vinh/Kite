import SwiftUI

/// The project rail's animations (spec §2, §5): short fades, and none at all with Reduce Motion (pure, tested).
extension Motion {
    /// A tile's or footer button's hover plate: ease-out over `Timing.hoverIn`; `nil` (no animation) with Reduce
    /// Motion.
    static func railHover(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.hoverIn)
    }

    /// The active plate and accent bar when the current project changes: ease-out over
    /// `Timing.projectRailSelectionFade`; `nil` with Reduce Motion.
    static func railSelection(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.projectRailSelectionFade)
    }

    /// The rail growing or shrinking between collapsed and expanded (Floating Glass spec §8): a spring (response 0.3,
    /// damping 0.9); `nil` (an instant change) with Reduce Motion.
    static func railExpand(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(
            response: Timing.railExpandSpringResponse,
            dampingFraction: Timing.railExpandSpringDamping
        )
    }

    /// Tiles sliding into a new order after a drop (spec §2: 180 ms); `nil` with Reduce Motion (spec §5: no slide).
    static func railReorder(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.projectRailReorder)
    }
}
