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
        #expect(Motion.railExpand(reduceMotion: true) == nil)
        #expect(Motion.railReorder(reduceMotion: true) == nil)
    }

    /// Brief 28b: expand / collapse over 200 ms; tiles slide into a new order over 180 ms (spec §2).
    @Test func railExpandAndReorderDurations() {
        #expect(Motion.railExpand(reduceMotion: false) == .easeInOut(duration: 0.2))
        #expect(Motion.railReorder(reduceMotion: false) == .easeOut(duration: 0.18))
    }
}
