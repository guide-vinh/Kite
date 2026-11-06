import SwiftUI

/// The branch button's animations (git spec §8): with Reduce Motion the plate changes at once.
extension Motion {
    /// The hover plate: 120 ms in, 150 ms out; `nil` (instant) with Reduce Motion.
    static func branchButtonHover(isHovering: Bool, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : hover(isHovering: isHovering)
    }

    /// The progress bar's part sliding along its track, back and forth.
    static var branchProgressSlide: Animation {
        .easeInOut(duration: Timing.gitProgressSlide).repeatForever(autoreverses: true)
    }

    /// The branch name cross-fading to the new one after a switch: 120 ms.
    static var branchTitleFade: Animation {
        .easeOut(duration: Timing.crossFade)
    }
}
