import AppKit
@testable import TerminalKit
import Testing

/// The lines a trackpad swipe scrolls (brief KX-07): coalescing scrolls into one redraw per frame must not change
/// them. A swipe of real `NSEvent`s (`WheelSwipe`: precise deltas, phases, momentum) moves the viewport exactly the
/// lines of a plain model of the accumulator (points over the cell height, the fraction kept, dropped when a gesture
/// begins), whether the rows are read after every event, every few events or only at the end.
@MainActor
struct GridWheelLinesTests {
    static let scrollbackLines = 3000

    /// The model: whole lines per event toward zero, the fraction carried, reset when a gesture begins.
    static func modelLines(_ events: [NSEvent], cellHeight: CGFloat) -> Int {
        var pending: CGFloat = 0
        var total = 0
        for event in events {
            if event.phase.contains(.began) {
                pending = 0
            }
            pending += event.scrollingDeltaY / cellHeight
            let whole = pending.rounded(.towardZero)
            pending -= whole
            total += Int(whole)
        }
        return total
    }

    /// The swipe's events, checked to carry the deltas, phases and precision a trackpad sends.
    static func events(direction: Double) throws -> [NSEvent] {
        let swipe = WheelSwipe(direction: direction)
        let events = swipe.frames.flatMap(\.self)
        let precise = !events.contains { !$0.hasPreciseScrollingDeltas }
        let momentum = events.contains { $0.momentumPhase.contains(.changed) }
        #expect(precise)
        #expect(events.first?.phase.contains(.began) == true)
        #expect(momentum)
        #expect(abs(events.map(\.scrollingDeltaY).reduce(0, +) - swipe.totalDelta) < 1)
        return events
    }

    @Test(arguments: [1, 3, 1000])
    func aSwipeScrollsTheModelsLinesHoweverOftenTheRowsAreRead(readEvery: Int) throws {
        let harness = try GridMouseHarness()
        harness.feedLines(Self.scrollbackLines)
        let height = harness.view.renderer.metrics.cellHeight
        let up = try Self.events(direction: 1)
        let expected = Self.modelLines(up, cellHeight: height)
        #expect(expected > harness.gridRows, "the swipe scrolls more than a view")
        for (index, event) in up.enumerated() {
            harness.view.scrollWheel(with: event)
            if index.isMultiple(of: readEvery) {
                _ = harness.view.drawnRows
            }
        }
        #expect(harness.view.viewport.scrollOffset == expected)
        let top = harness.view.viewport.topLine
        #expect(harness.drawnTexts.first == "line\(top)", "the rows follow the offset")
        let down = try Self.events(direction: -1)
        for event in down {
            harness.view.scrollWheel(with: event)
        }
        let back = Self.modelLines(down, cellHeight: height)
        #expect(harness.view.viewport.scrollOffset == max(0, expected + back))
        #expect(harness.bytes.isEmpty)
    }
}
