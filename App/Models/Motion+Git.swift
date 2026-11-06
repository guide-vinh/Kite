import SwiftUI

/// The branch button's animations (git spec §8): with Reduce Motion the plate changes at once.
extension Motion {
    /// The hover plate: 120 ms in, 150 ms out; `nil` (instant) with Reduce Motion.
    static func branchButtonHover(isHovering: Bool, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : hover(isHovering: isHovering)
    }

    /// A Changes row's actions appearing on hover: a 120 ms fade; `nil` (instant) with Reduce Motion.
    static func changeRowActions(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: Timing.hoverIn)
    }

    /// Rows moving between the Changes sections: 180 ms, a 120 ms cross-fade with Reduce Motion.
    static func changeRowMove(reduceMotion: Bool) -> Animation {
        .easeOut(duration: reduceMotion ? Timing.crossFade : Timing.chipMove)
    }

    /// The commit success line and toast: 160 ms in, 300 ms out; no slide, so the same with Reduce Motion.
    static func commitToast(isShowing: Bool) -> Animation {
        isShowing
            ? .easeOut(duration: Timing.commitToastFadeIn)
            : .easeIn(duration: Timing.commitToastFadeOut)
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
