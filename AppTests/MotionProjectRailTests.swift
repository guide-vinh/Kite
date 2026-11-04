@testable import Kite
import SwiftUI
import Testing

/// The rail's fades (brief 28 fix round 3): short, and none at all with Reduce Motion.
struct MotionProjectRailTests {
    @Test func railHoverFadesOver120Milliseconds() {
        #expect(Motion.railHover(reduceMotion: false) == .easeOut(duration: 0.12))
    }

    @Test func railSelectionFadesOver150Milliseconds() {
        #expect(Motion.railSelection(reduceMotion: false) == .easeOut(duration: 0.15))
    }

    @Test func railHasNoAnimationWithReduceMotion() {
        #expect(Motion.railHover(reduceMotion: true) == nil)
        #expect(Motion.railSelection(reduceMotion: true) == nil)
    }
}
