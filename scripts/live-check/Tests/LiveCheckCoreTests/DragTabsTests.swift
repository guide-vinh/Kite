import CoreGraphics
import LiveCheckCore
import Testing

/// The DRAGTABS check's catalog entry and the real-pointer drag's guard (`DT.move`, `PointerDragPolicy`).
struct DragTabsTests {
    static let ids = ["DT.move", "DT.pointer"]
    static let withManualParts = ["DT.move", "DT.pointer"]

    @Test func thePointerPassIsAutomatedWithAShortIdleAndCoversEveryDrag() throws {
        let check = try #require(CheckCatalog().check(id: "DT.pointer"))
        #expect(check.requirement == .automated)
        #expect(Timing.dtPointerMinimumIdle == .seconds(2))
        #expect(Timing.dtPointerSettle > Timing.dtPointerMinimumIdle, "our own drag never makes the next one wait")
        for part in ["(a)", "(b)", "(c)", "(d)", "(e)", "idle at least 2 s", "run.sh"] {
            #expect(check.expected.contains(part), "\(part)")
        }
        let busy = PointerDragPolicy.refusal(
            idleSeconds: 1.5, startOwner: 7, endOwner: 7, copy: 7, minimumIdle: Timing.dtPointerMinimumIdle
        )
        #expect(busy?.contains("2 s idle") == true)
    }

    @Test func framesReadAsStillMovedOrWidenedWithinTheTolerance() {
        let window = CGRect(x: 100, y: 50, width: 1200, height: 800)
        #expect(DragPointerFrames.unchanged(window, window.offsetBy(dx: 1, dy: -1)))
        #expect(!DragPointerFrames.unchanged(window, window.offsetBy(dx: 40, dy: 0)))
        #expect(DragPointerFrames.moved(window, window.offsetBy(dx: 40, dy: 20), by: CGVector(dx: 40, dy: 20)))
        #expect(!DragPointerFrames.moved(window, window, by: CGVector(dx: 40, dy: 20)))
        let sidebar = CGRect(x: 100, y: 50, width: 260, height: 800)
        #expect(DragPointerFrames.widened(sidebar, CGRect(x: 100, y: 50, width: 300, height: 800), by: 40))
        #expect(!DragPointerFrames.widened(sidebar, sidebar, by: 40))
        #expect(DragPointerFrames.describe(sidebar) == "100,50 260×800")
        #expect(DragPointerFrames.describe(nil) == "none")
    }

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
