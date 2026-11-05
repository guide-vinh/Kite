import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Dirty-row invalidation on the display link (TE-REN-05).
@MainActor
struct TerminalGridViewInvalidationTests {
    private static let size = CGSize(width: 400, height: 300)

    private static func idleView() throws -> (TerminalEngine, TerminalGridView) {
        let engine = TerminalEngine(columns: 10, rows: 3)
        let view = try RenderTestSupport.view(engine: engine, size: size)
        view.renderNextFrame() // the first, full frame
        view.renderNextFrame()
        return (engine, view)
    }

    private static func rect(rows: ClosedRange<Int>, in view: TerminalGridView) -> CGRect {
        let height = view.renderer.metrics.cellHeight
        return CGRect(
            x: 0, y: CGFloat(rows.lowerBound) * height, width: view.bounds.width, height: CGFloat(rows.count) * height
        )
    }

    @Test func oneDirtyRowInvalidatesExactlyItAndItsNeighbours() throws {
        let (engine, view) = try Self.idleView()
        // Save cursor, rewrite row 5 (index 4), restore: only that row changes, the cursor does not move.
        engine.feed(Array("\u{1B}7\u{1B}[5;1Hrewritten\u{1B}8".utf8))
        view.renderNextFrame()
        #expect(view.lastInvalidatedRects == [Self.rect(rows: 3 ... 5, in: view)])
        #expect(view.rows[4].row.text(of: view.rows[4].row.cells[0]) == "r")
    }

    @Test func topRowHasNoNeighbourAbove() throws {
        let (engine, view) = try Self.idleView()
        engine.feed(Array("\u{1B}7\u{1B}[1;1Htop\u{1B}8".utf8))
        view.renderNextFrame()
        #expect(view.lastInvalidatedRects == [Self.rect(rows: 0 ... 1, in: view)])
    }

    @Test func cursorMoveInvalidatesOldAndNewCursorRows() throws {
        let (engine, view) = try Self.idleView()
        engine.feed(Array("\u{1B}[10;3H".utf8))
        view.renderNextFrame()
        #expect(view.lastInvalidatedRects == [Self.rect(rows: 0 ... 0, in: view), Self.rect(rows: 9 ... 9, in: view)])
    }

    @Test func linkRunsOnOutputAndPausesWhenIdle() async throws {
        let (engine, view) = try Self.idleView()
        #expect(view.isDisplayLinkPaused)
        engine.feed(Array("x".utf8))
        // The change hook hops to main through a task; wait for it.
        for _ in 0 ..< 100 where view.isDisplayLinkPaused {
            await Task.yield()
        }
        #expect(!view.isDisplayLinkPaused)
        view.renderNextFrame()
        #expect(!view.isDisplayLinkPaused)
        view.renderNextFrame()
        #expect(view.isDisplayLinkPaused)
    }

    @Test func scrollInvalidatesTheWholeView() throws {
        let (engine, view) = try Self.idleView()
        let rows = view.rows.count
        engine.feed(Array("\u{1B}[\(rows);1H\n\n".utf8))
        view.renderNextFrame()
        #expect(view.lastInvalidatedRects == [view.bounds])
    }
}
