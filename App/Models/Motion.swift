import SwiftUI

/// The app's animations, from `Timing`, with the design's Reduce Motion variants (pure, tested).
enum Motion {
    /// The raised chip of the selected editor tab or terminal pill: it moves to the new selection over 180 ms
    /// (easeOut), or cross-fades in place over 120 ms with Reduce Motion (Floating Glass spec §8).
    static func chipMove(reduceMotion: Bool) -> Animation {
        .easeOut(duration: reduceMotion ? Timing.crossFade : Timing.chipMove)
    }

    /// Whether the chip moves between tabs (`matchedGeometryEffect`) rather than cross-fading in place.
    static func chipMoves(reduceMotion: Bool) -> Bool {
        !reduceMotion
    }

    /// A chip sinking while pressed (80 ms easeOut), or `nil` (instant) with Reduce Motion.
    static func chipPress(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.chipPress)
    }

    /// Hover feedback (opacity only, so it is kept with Reduce Motion): ease-out, 120 ms in and 150 ms out.
    static func hover(isHovering: Bool) -> Animation {
        .easeOut(duration: isHovering ? Timing.hoverIn : Timing.hoverOut)
    }

    /// A popup card appearing (spec §8): scale 0.98 → 1 and fade over 160 ms (easeOut); with Reduce Motion a fade
    /// over 120 ms and no scale (`popupStartScale`).
    static func popupAppear(reduceMotion: Bool) -> Animation {
        .easeOut(duration: reduceMotion ? Timing.crossFade : Timing.popupAppear)
    }

    /// The card's scale before it appears: `Layout.popupAppearScale`, or 1 (no scale) with Reduce Motion.
    static func popupStartScale(reduceMotion: Bool) -> CGFloat {
        reduceMotion ? 1 : Layout.popupAppearScale
    }

    /// A popup card fading away (spec §8): 120 ms easeIn, the same with Reduce Motion (a fade only).
    static var popupDismiss: Animation {
        .easeIn(duration: Timing.popupDismiss)
    }
}
