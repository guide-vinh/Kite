import CoreGraphics
import LiveCheckCore
import Testing

struct DragPathTests {
    /// One press and one release, whatever the way.
    @Test func aPathByAMiddlePointIsOneDrag() {
        let middle = CGPoint(x: 20, y: 0)
        let events = DragPath.events(from: .zero, by: middle, to: CGPoint(x: 0, y: 40), steps: 2)
        #expect(events.map(\.phase) == [.down, .dragged, .dragged, .dragged, .dragged, .up])
        #expect(events[2].point == middle)
        #expect(events.last?.point == CGPoint(x: 0, y: 40))
    }
}
