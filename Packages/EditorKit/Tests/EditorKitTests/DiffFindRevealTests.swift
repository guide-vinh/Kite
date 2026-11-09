@testable import EditorKit
import Foundation
import Testing

/// Where a column scrolls to show a find match.
struct DiffFindRevealTests {
    private static let fade: CGFloat = 24
    private let viewport = DiffFindReveal.Viewport(
        origin: CGPoint(x: 100, y: 200), width: 300, height: 400, topInset: 30
    )

    private func origin(_ rect: CGRect, lineEnd: CGFloat = 0) -> CGPoint {
        DiffFindReveal.origin(revealing: rect, lineEnd: lineEnd, in: viewport, fadeWidth: Self.fade)
    }

    @Test func aMatchOnScreenDoesNotMove() {
        #expect(origin(CGRect(x: 150, y: 300, width: 40, height: 19)) == viewport.origin)
    }

    @Test func aMatchAboveComesBelowTheBar() {
        #expect(origin(CGRect(x: 150, y: 100, width: 40, height: 19)).y == 70)
    }

    @Test func aMatchUnderTheBarComesBelowIt() {
        #expect(origin(CGRect(x: 150, y: 210, width: 40, height: 19)).y == 180)
    }

    @Test func aMatchBelowComesUpToTheBottom() {
        #expect(origin(CGRect(x: 150, y: 700, width: 40, height: 19)).y == 319)
    }

    @Test func aMatchPastTheEdgeOfARowThatFitsMovesOnlyToItsOwnEnd() {
        // The row ends at 460, past the pane's edge at 400, so it is cut, and the fade would cover the match.
        let rect = CGRect(x: 395, y: 300, width: 40, height: 19)
        #expect(origin(rect, lineEnd: 460).x == 435 + Self.fade - 300)
    }

    @Test func aCutRowLeavesTheFadeClearOfTheMatch() {
        // The match is on screen but ends inside the fade at the pane's edge.
        let rect = CGRect(x: 360, y: 300, width: 30, height: 19)
        let origin = origin(rect, lineEnd: 900)
        #expect(origin.x == 390 + Self.fade - 300)
        #expect(rect.maxX <= origin.x + 300 - Self.fade)
    }

    @Test func aRowEndingJustPastTheMatchMovesOnlyToTheRowsEnd() {
        let rect = CGRect(x: 360, y: 300, width: 30, height: 19)
        #expect(origin(rect, lineEnd: 405).x == 105)
    }

    @Test func aRowThatEndsOnScreenHasNoFadeSoItStaysPut() {
        #expect(origin(CGRect(x: 370, y: 300, width: 28, height: 19), lineEnd: 398).x == 100)
    }

    @Test func aMatchBeforeTheLeadingEdgeComesToIt() {
        #expect(origin(CGRect(x: 60, y: 300, width: 30, height: 19), lineEnd: 900).x == 60)
    }

    @Test func aMatchWiderThanThePaneKeepsItsStart() {
        let rect = CGRect(x: 500, y: 300, width: 800, height: 19)
        #expect(origin(rect, lineEnd: 2000).x == 500)
    }
}
