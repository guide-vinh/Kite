@testable import Kite
import SwiftUI
import Testing

struct MotionTests {
    /// Floating Glass spec §8: the selected chip moves to the new tab over 180 ms, easeOut.
    @Test func chipMovesIn180MillisecondsEaseOut() {
        #expect(Motion.chipMove(reduceMotion: false) == .easeOut(duration: 0.18))
        #expect(Motion.chipMoves(reduceMotion: false))
    }

    /// With Reduce Motion the chip does not slide: it cross-fades in place over 120 ms.
    @Test func chipCrossFadesInPlaceWithReduceMotion() {
        #expect(Motion.chipMove(reduceMotion: true) == .easeOut(duration: 0.12))
        #expect(!Motion.chipMoves(reduceMotion: true))
    }

    /// Pressed (the chip sinking) is 80 ms easeOut, instant with Reduce Motion.
    @Test func chipPressIs80MillisecondsOrInstant() {
        #expect(Motion.chipPress(reduceMotion: false) == .easeOut(duration: 0.08))
        #expect(Motion.chipPress(reduceMotion: true) == nil)
    }

    @Test func hoverIs120MillisecondsInAnd150Out() {
        #expect(Motion.hover(isHovering: true) == .easeOut(duration: 0.12))
        #expect(Motion.hover(isHovering: false) == .easeOut(duration: 0.15))
    }
}
