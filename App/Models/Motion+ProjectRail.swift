import SwiftUI

/// The project rail's animations (spec §2, §5): short fades, and none at all with Reduce Motion (pure, tested).
extension Motion {
    /// A tile's or footer button's hover plate: ease-out over `Timing.projectRailHoverFade`; `nil` (no animation)
    /// with Reduce Motion.
    static func railHover(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.projectRailHoverFade)
    }

    /// The active plate and accent bar when the current project changes: ease-out over
    /// `Timing.projectRailSelectionFade`; `nil` with Reduce Motion.
    static func railSelection(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.projectRailSelectionFade)
    }
}
