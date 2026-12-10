import CoreGraphics
import LiveCheckCore
import Testing

struct PointerApproachTests {
    /// F1HARNESS: every move has real motion; the caller's last move onto the point has motion too.
    @Test func theApproachMovesNearerWithoutReachingThePoint() {
        let point = CGPoint(x: 100, y: 50)
        let points = PointerApproach.points(to: point, offset: CGVector(dx: -4, dy: -2), steps: 2)
        #expect(points == [CGPoint(x: 96, y: 48), CGPoint(x: 98, y: 49)])
        #expect(!points.contains(point))
    }

    /// The defaults: at least two moves before the press, counting the one onto the point.
    @Test func theDefaultApproachHasMotionOnEveryMove() {
        let point = CGPoint(x: 10, y: 10)
        let moves = PointerApproach.points(to: point) + [point]
        #expect(moves.count >= 2)
        for (from, to) in zip(moves, moves.dropFirst()) {
            #expect(from != to)
        }
    }

    /// A step count below one still moves once.
    @Test func noStepsStillMovesOnce() {
        let points = PointerApproach.points(to: .zero, offset: CGVector(dx: -3, dy: -2), steps: 0)
        #expect(points == [CGPoint(x: -3, y: -2)])
    }
}
