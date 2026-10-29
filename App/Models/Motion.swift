import SwiftUI

/// The app's animations, from `Timing`, with the design's Reduce Motion variants (pure, tested).
enum Motion {
    /// The active tab indicator: a no-overshoot spring, or a short cross-fade in place with Reduce Motion.
    static func tabIndicator(reduceMotion: Bool) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: Timing.tabIndicatorReducedMotion)
        }
        return .spring(response: Timing.tabIndicator, dampingFraction: Timing.tabIndicatorDamping)
    }

    /// Whether the indicator moves between tabs (`matchedGeometryEffect`) rather than cross-fading in place.
    static func tabIndicatorMoves(reduceMotion: Bool) -> Bool {
        !reduceMotion
    }

    /// Hover feedback (opacity only, so it is kept with Reduce Motion): ease-out, 120 ms in and 150 ms out.
    static func hover(isHovering: Bool) -> Animation {
        .easeOut(duration: isHovering ? Timing.hoverIn : Timing.hoverOut)
    }
}
