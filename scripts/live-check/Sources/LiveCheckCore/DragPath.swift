import CoreGraphics
import Foundation

/// The mouse events of a PID-posted drag (`InputGate.drag`): leftMouseDown at the start, `steps` leftMouseDragged on
/// the straight line to the end (the last one at the end), leftMouseUp at the end. At least one dragged event.
public enum DragPath {
    public enum Phase: Sendable, Equatable {
        case down
        case dragged
        case up
    }

    public struct Event: Sendable, Equatable {
        public let phase: Phase
        public let point: CGPoint
    }

    public static func events(from start: CGPoint, to end: CGPoint, steps: Int) -> [Event] {
        let count = max(steps, 1)
        let dragged = (1 ... count).map { index in
            let fraction = CGFloat(index) / CGFloat(count)
            let point = CGPoint(x: start.x + (end.x - start.x) * fraction, y: start.y + (end.y - start.y) * fraction)
            return Event(phase: .dragged, point: point)
        }
        return [Event(phase: .down, point: start)] + dragged + [Event(phase: .up, point: end)]
    }

    /// The same by way of `middle`, with `steps` moves on each half. A list row dragged straight up or down starts
    /// selecting rows instead of a drag; a first move to the side starts the drag.
    public static func events(from start: CGPoint, by middle: CGPoint, to end: CGPoint, steps: Int) -> [Event] {
        events(from: start, to: middle, steps: steps).dropLast() + events(from: middle, to: end, steps: steps)
            .dropFirst()
    }
}
