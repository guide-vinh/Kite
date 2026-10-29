@testable import Kite
import SwiftUI
import Testing

struct MotionTests {
    @Test func tabIndicatorSpringsWithoutOvershoot() {
        #expect(Motion.tabIndicator(reduceMotion: false) == .spring(response: 0.25, dampingFraction: 0.9))
        #expect(Motion.tabIndicatorMoves(reduceMotion: false))
    }

    @Test func tabIndicatorCrossFadesInPlaceWithReduceMotion() {
        #expect(Motion.tabIndicator(reduceMotion: true) == .easeInOut(duration: 0.15))
        #expect(!Motion.tabIndicatorMoves(reduceMotion: true))
    }

    @Test func hoverIs120MillisecondsInAnd150Out() {
        #expect(Motion.hover(isHovering: true) == .easeOut(duration: 0.12))
        #expect(Motion.hover(isHovering: false) == .easeOut(duration: 0.15))
    }
}
