import CoreGraphics
import LiveCheckCore
import Testing

/// The DRAGTABS check's catalog entry and the real-pointer drag's guard (`DT.move`, `PointerDragPolicy`).
struct DragTabsTests {
    static let ids = ["DT.move"]
    static let withManualParts = ["DT.move"]

    @Test func catalogHasTheCheckAutomatedWithItsIdleRule() throws {
        let check = try #require(CheckCatalog().check(id: "DT.move"))
        #expect(check.requirement == .automated)
        #expect(check.expected.contains("in-sync") && check.expected.contains("idle at least 20 s"))
    }

    @Test func aDragWaitsForTwentySecondsOfIdle() {
        #expect(Timing.pointerDragMinimumIdle == .seconds(20))
        let busy = PointerDragPolicy.refusal(idleSeconds: 19.5, startOwner: 7, endOwner: 7, copy: 7)
        #expect(busy?.contains("20 s idle") == true)
        #expect(PointerDragPolicy.refusal(idleSeconds: 20, startOwner: 7, endOwner: 7, copy: 7) == nil)
    }

    @Test func bothEndsMustBeOverTheCopy() {
        #expect(PointerDragPolicy.refusal(idleSeconds: 60, startOwner: 8, endOwner: 7, copy: 7) != nil)
        #expect(PointerDragPolicy.refusal(idleSeconds: 60, startOwner: 7, endOwner: nil, copy: 7) != nil)
        #expect(PointerDragPolicy.refusal(idleSeconds: 60, startOwner: 7, endOwner: 7, copy: 7) == nil)
    }

    @Test func aCursorMovedBySomeoneElseStopsTheDrag() {
        let at = CGPoint(x: 100, y: 200)
        #expect(!PointerDragPolicy.wasTaken(expected: at, actual: CGPoint(x: 101, y: 199)))
        #expect(PointerDragPolicy.wasTaken(expected: at, actual: CGPoint(x: 140, y: 200)))
        #expect(PointerDragPolicy.wasTaken(expected: at, actual: CGPoint(x: 100, y: 230)))
    }
}
